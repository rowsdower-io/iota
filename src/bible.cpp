#include "bible.h"
#include "qwerty.h"

#include <QFile>

bool Bible::load(const QString &path, QString *errorMessage) {
    m_verses.clear();
    m_books.clear();
    m_modes.clear();

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        if (errorMessage)
            *errorMessage = file.errorString();
        return false;
    }

    const QByteArray raw = file.readAll();
    int pos = 0;
    // Strip UTF-8 BOM when present on the first line of bsb.txt.
    if (raw.startsWith("\xEF\xBB\xBF"))
        pos = 3;

    m_verses.reserve(31200);
    QHash<QString, int> bookLookup;

    while (pos < raw.size()) {
        int lineEnd = raw.indexOf('\n', pos);
        if (lineEnd < 0)
            lineEnd = raw.size();
        int trimmedEnd = lineEnd;
        if (trimmedEnd > pos && raw[trimmedEnd - 1] == '\r')
            --trimmedEnd;

        const int tab = raw.indexOf('\t', pos);
        if (tab > pos && tab < trimmedEnd) {
            const QString ref = QString::fromUtf8(raw.constData() + pos, tab - pos).trimmed();
            const int space = ref.lastIndexOf(' ');
            const int colon = space > 0 ? ref.indexOf(':', space + 1) : -1;

            if (space > 0 && colon > space + 1) {
                bool chapOk = false;
                bool verseOk = false;
                const int chapter = QStringView(ref).mid(space + 1, colon - space - 1).toInt(&chapOk);
                const int verseNum = QStringView(ref).mid(colon + 1).toInt(&verseOk);

                if (chapOk && verseOk && chapter > 0 && verseNum > 0) {
                    const QString text = Qwerty::normalizeVerseText(
                        QString::fromUtf8(raw.constData() + tab + 1, trimmedEnd - tab - 1));
                    if (!text.isEmpty()) {
                        const QString bookName = ref.left(space);
                        int bookIndex = bookLookup.value(bookName, -1);
                        if (bookIndex < 0) {
                            bookIndex = m_books.size();
                            bookLookup.insert(bookName, bookIndex);
                            BookInfo info;
                            info.name = bookName;
                            info.firstVerseIndex = m_verses.size();
                            m_books.push_back(info);
                        }

                        const int verseIdx = m_verses.size();
                        BookInfo &book = m_books[bookIndex];
                        ++book.verseCount;
                        while (book.chapterStartIndices.size() < chapter)
                            book.chapterStartIndices.push_back(-1);
                        if (book.chapterStartIndices[chapter - 1] < 0)
                            book.chapterStartIndices[chapter - 1] = verseIdx;

                        Verse v;
                        v.reference = ref;
                        v.text = text;
                        v.bookIndex = bookIndex;
                        v.chapter = chapter;
                        v.verseNumber = verseNum;
                        m_verses.push_back(std::move(v));
                    }
                }
            }
        }

        pos = lineEnd + 1;
    }

    if (m_verses.isEmpty()) {
        if (errorMessage)
            *errorMessage = QStringLiteral("No verses found in %1").arg(path);
        return false;
    }

    buildModes();
    return true;
}

void Bible::buildModes() {
    m_modes.resize(6);
    m_modes[Scripture].reserve(m_verses.size());

    for (int i = 0; i < m_verses.size(); ++i) {
        const Verse &v = m_verses[i];
        const QString &t = v.text;
        m_modes[Scripture].push_back(i);

        if (t.size() >= 18 && t.size() <= 75)
            m_modes[ShortVerses].push_back(i);

        int letters = 0;
        int homeRow = 0;
        int punct = 0;
        int uppers = 0;
        bool hasDigit = false;
        bool hasRichPunct = false;

        for (const QChar ch : t) {
            if (ch.isLetter()) {
                ++letters;
                if (ch.isUpper())
                    ++uppers;
                if (Qwerty::isHomeRowChar(ch))
                    ++homeRow;
            } else if (ch.isDigit()) {
                hasDigit = true;
                ++punct;
            } else if (!ch.isSpace()) {
                ++punct;
                if (ch == '"' || ch == ':' || ch == ';' || ch == '?' || ch == '!' || ch == '-' || ch == '(')
                    hasRichPunct = true;
            }
        }

        // Home-row focus: verses where at least 44% of letters live on the home row.
        if (letters >= 15 && t.size() <= 120 && homeRow * 100 >= letters * 44)
            m_modes[HomeRowFocus].push_back(i);

        // Smooth flow: no digits, light punctuation, comfortable length.
        if (!hasDigit && punct <= 3 && t.size() >= 25 && t.size() <= 95)
            m_modes[SmoothFlow].push_back(i);

        // Punctuation & capitals: drills Shift and pinky symbols.
        if ((hasRichPunct && uppers >= 2) || punct >= 5)
            m_modes[PunctuationAndCapitals].push_back(i);

        const QString &book = m_books[v.bookIndex].name;
        if (book == QLatin1String("Psalms") || book == QLatin1String("Proverbs"))
            m_modes[PsalmsAndProverbs].push_back(i);
    }

    // Small test corpora may not match every heuristic filter; fall back to all
    // verses so every mode stays usable.
    for (int m = 1; m < m_modes.size(); ++m) {
        if (m_modes[m].isEmpty())
            m_modes[m] = m_modes[Scripture];
    }
}

const QVector<int> &Bible::modeIndices(int mode) const {
    static const QVector<int> empty;
    if (mode < 0 || mode >= m_modes.size())
        return empty;
    return m_modes[mode];
}

int Bible::verseIndexForPassage(int bookIndex, int chapter) const {
    if (bookIndex < 0 || bookIndex >= m_books.size())
        return -1;
    const BookInfo &book = m_books[bookIndex];
    if (chapter >= 1 && chapter <= book.chapterStartIndices.size()) {
        const int idx = book.chapterStartIndices[chapter - 1];
        if (idx >= 0)
            return idx;
    }
    return book.firstVerseIndex;
}

int Bible::defaultScripturePosition() const {
    for (int i = 0; i < m_books.size(); ++i) {
        if (m_books[i].name == QLatin1String("John")) {
            const int idx = verseIndexForPassage(i, 1);
            return idx >= 0 ? idx : 0;
        }
    }
    return 0;
}
