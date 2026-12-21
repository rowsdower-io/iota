#include "backend.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QStandardPaths>
#include <QVariantMap>
#include <cmath>

namespace {

QString defaultStatePath() {
    const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    return (base.isEmpty() ? QDir::homePath() + "/.local/state" : base) + "/iota/progress.json";
}

} // namespace

Backend::Backend(const QString &biblePath, const QString &statePath, QObject *parent)
    : QObject(parent), m_statePath(statePath.isEmpty() ? defaultStatePath() : statePath) {
    const QString source = biblePath.isEmpty() ? QStringLiteral(":/bsb.txt") : biblePath;
    if (!m_bible.load(source, &m_errorMessage)) {
        updateTargetGuide();
        return;
    }

    m_booksModel.reserve(m_bible.books().size());
    for (const Bible::BookInfo &book : m_bible.books()) {
        QVariantMap entry;
        entry.insert("name", book.name);
        entry.insert("chapters", book.chapterStartIndices.size());
        m_booksModel.push_back(entry);
    }

    loadProgress();
    resetTypingState();
}

int Backend::currentGlobalVerseIndex() const {
    const auto &indices = m_bible.modeIndices(m_practiceMode);
    if (indices.isEmpty())
        return -1;
    const int pos = qBound(0, m_modePosition, static_cast<int>(indices.size()) - 1);
    return indices[pos];
}

QString Backend::verseReference() const {
    const int idx = currentGlobalVerseIndex();
    return idx >= 0 ? m_bible.verses()[idx].reference : QString();
}

QString Backend::verseText() const {
    const int idx = currentGlobalVerseIndex();
    return idx >= 0 ? m_bible.verses()[idx].text : QString();
}

int Backend::currentBookIndex() const {
    const int idx = currentGlobalVerseIndex();
    return idx >= 0 ? m_bible.verses()[idx].bookIndex : 0;
}

int Backend::currentChapter() const {
    const int idx = currentGlobalVerseIndex();
    return idx >= 0 ? m_bible.verses()[idx].chapter : 1;
}

int Backend::accuracy() const {
    if (m_totalKeystrokes <= 0)
        return 100;
    return qBound(0, static_cast<int>(std::lround(100.0 * m_correctKeystrokes / m_totalKeystrokes)), 100);
}

void Backend::typeText(const QString &text) {
    if (!loaded() || text.isEmpty())
        return;

    const QString target = verseText();
    if (target.isEmpty() || m_completed)
        return;

    for (const QChar ch : text) {
        if (ch.unicode() < 32 || ch.unicode() >= 127)
            continue;
        if (m_completed)
            break;

        if (!m_timerRunning) {
            m_timer.start();
            m_timerRunning = true;
        }

        const Qwerty::KeyGuide pressed = Qwerty::guideForChar(ch);
        m_lastKeyId = pressed.keyId;
        ++m_keyEventCounter;

        // Already at the end of the verse with uncorrected mistakes: require
        // Backspace rather than overflowing past the verse text.
        if (m_typedText.size() >= target.size()) {
            m_lastKeyCorrect = false;
            ++m_totalKeystrokes;
            ++m_errorCount;
            continue;
        }

        const QChar expected = target.at(m_typedText.size());
        ++m_totalKeystrokes;
        m_typedText.append(ch);

        if (ch == expected) {
            ++m_correctKeystrokes;
            m_lastKeyCorrect = true;
        } else {
            m_lastKeyCorrect = false;
            ++m_errorCount;
        }

        updateErrorState();
        if (!m_hasError && m_typedText.size() == target.size()) {
            m_completed = true;
            updateWpm();
            ++m_versesCompleted;
            if (m_wpm > m_bestWpm)
                m_bestWpm = m_wpm;
            saveProgress();
            emit statsChanged();
        }
    }

    if (!m_completed)
        updateWpm();
    updateTargetGuide();
    emit typingChanged();
}

void Backend::backspace() {
    if (!loaded() || m_completed || m_typedText.isEmpty())
        return;

    m_typedText.chop(1);
    m_lastKeyId = QStringLiteral("backspace");
    m_lastKeyCorrect = true;
    ++m_keyEventCounter;
    updateErrorState();
    updateWpm();
    updateTargetGuide();
    emit typingChanged();
}

void Backend::restartVerse() {
    if (!loaded())
        return;
    resetTypingState();
    emit typingChanged();
}

void Backend::nextVerse() {
    const auto &indices = m_bible.modeIndices(m_practiceMode);
    if (indices.isEmpty())
        return;
    m_modePosition = (m_modePosition + 1) % indices.size();
    resetTypingState();
    saveProgress();
    emit stateChanged();
    emit typingChanged();
}

void Backend::previousVerse() {
    const auto &indices = m_bible.modeIndices(m_practiceMode);
    if (indices.isEmpty())
        return;
    m_modePosition = (m_modePosition - 1 + indices.size()) % indices.size();
    resetTypingState();
    saveProgress();
    emit stateChanged();
    emit typingChanged();
}

void Backend::randomVerse() {
    const auto &indices = m_bible.modeIndices(m_practiceMode);
    if (indices.size() <= 1)
        return;
    int next = m_modePosition;
    while (next == m_modePosition)
        next = static_cast<int>(QRandomGenerator::global()->bounded(static_cast<quint32>(indices.size())));
    m_modePosition = next;
    resetTypingState();
    saveProgress();
    emit stateChanged();
    emit typingChanged();
}

void Backend::setPracticeMode(int mode) {
    if (!loaded())
        return;
    const int clamped = qBound(0, mode, 5);
    if (clamped == m_practiceMode)
        return;
    m_practiceMode = clamped;
    m_modePosition = 0;
    resetTypingState();
    saveProgress();
    emit stateChanged();
    emit typingChanged();
}

void Backend::selectPassage(int bookIndex, int chapter) {
    if (!loaded())
        return;
    const int globalIndex = m_bible.verseIndexForPassage(bookIndex, chapter);
    if (globalIndex < 0)
        return;
    m_practiceMode = Bible::Scripture;
    m_modePosition = globalIndex;
    resetTypingState();
    saveProgress();
    emit stateChanged();
    emit typingChanged();
}

void Backend::resetTypingState() {
    m_typedText.clear();
    m_completed = false;
    m_hasError = false;
    m_lastKeyCorrect = true;
    m_lastKeyId.clear();
    m_timerRunning = false;
    m_totalKeystrokes = 0;
    m_correctKeystrokes = 0;
    m_errorCount = 0;
    m_wpm = 0;
    updateTargetGuide();
}

void Backend::updateErrorState() {
    const QString target = verseText();
    m_hasError = false;
    for (int i = 0; i < m_typedText.size() && i < target.size(); ++i) {
        if (m_typedText.at(i) != target.at(i)) {
            m_hasError = true;
            return;
        }
    }
}

void Backend::updateTargetGuide() {
    const QString target = verseText();
    if (target.isEmpty()) {
        m_targetGuide = Qwerty::KeyGuide{};
        return;
    }
    if (m_completed) {
        m_targetGuide = Qwerty::guideForChar(QChar('\n'));
        return;
    }
    // Any mistyped character must be backspaced before the verse can finish,
    // so guide the right pinky to Backspace until the typed prefix is clean.
    if (m_hasError) {
        m_targetGuide = Qwerty::guideForChar(QChar('\b'));
        return;
    }
    m_targetGuide = Qwerty::guideForChar(target.at(m_typedText.size()));
}

void Backend::updateWpm() {
    if (!m_timerRunning || m_typedText.isEmpty()) {
        m_wpm = 0;
        return;
    }
    const QString target = verseText();
    int correctChars = 0;
    for (int i = 0; i < m_typedText.size() && i < target.size(); ++i) {
        if (m_typedText.at(i) == target.at(i))
            ++correctChars;
    }
    // Floor elapsed time at 0.5 seconds so the first keystroke doesn't spike WPM.
    const double elapsedMinutes = std::max(m_timer.elapsed() / 60000.0, 0.5 / 60.0);
    const double words = correctChars / 5.0;
    m_wpm = qBound(0, static_cast<int>(std::lround(words / elapsedMinutes)), 300);
}

void Backend::loadProgress() {
    QFile file(m_statePath);
    if (!file.open(QIODevice::ReadOnly))
        return;
    const QJsonObject obj = QJsonDocument::fromJson(file.readAll()).object();
    m_practiceMode = qBound(0, obj.value("mode").toInt(0), 5);
    const auto &indices = m_bible.modeIndices(m_practiceMode);
    if (!indices.isEmpty())
        m_modePosition = qBound(0, obj.value("position").toInt(0), static_cast<int>(indices.size()) - 1);
    m_versesCompleted = std::max(0, obj.value("versesCompleted").toInt(0));
    m_bestWpm = std::max(0, obj.value("bestWpm").toInt(0));
}

void Backend::saveProgress() const {
    if (m_statePath.isEmpty())
        return;
    const QFileInfo info(m_statePath);
    QDir().mkpath(info.absolutePath());

    QJsonObject obj;
    obj.insert("mode", m_practiceMode);
    obj.insert("position", m_modePosition);
    obj.insert("versesCompleted", m_versesCompleted);
    obj.insert("bestWpm", m_bestWpm);

    QSaveFile file(m_statePath);
    file.setDirectWriteFallback(false);
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(obj).toJson(QJsonDocument::Compact));
        file.commit();
    }
}
