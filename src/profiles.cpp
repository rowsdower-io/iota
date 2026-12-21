#include "profiles.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QSaveFile>
#include <QSet>
#include <QVariantMap>
#include <algorithm>
#include <cmath>

namespace {

constexpr int kMaxHistoryPerUser = 500;

QString sanitizeSlug(const QString &name) {
    QString slug;
    for (const QChar ch : name.toLower()) {
        if (ch.isLetterOrNumber())
            slug.append(ch);
        else if ((ch.isSpace() || ch == '-' || ch == '_') && !slug.endsWith('-'))
            slug.append('-');
    }
    while (slug.startsWith('-'))
        slug.remove(0, 1);
    while (slug.endsWith('-'))
        slug.chop(1);
    return slug.isEmpty() ? QStringLiteral("user") : slug;
}

} // namespace

ProfileStore::ProfileStore() {
    ensureDefaultUser();
}

void ProfileStore::setDefaultPosition(int position) {
    m_defaultPosition = std::max(0, position);
    if (m_users.size() == 1 && m_users[0].versesCompleted == 0 && m_users[0].history.isEmpty())
        m_users[0].modePosition = m_defaultPosition;
}

void ProfileStore::ensureDefaultUser() {
    if (!m_users.isEmpty())
        return;
    UserProfile user;
    user.id = QStringLiteral("default");
    user.name = QStringLiteral("Default");
    user.modePosition = m_defaultPosition;
    m_users.push_back(user);
    m_activeIndex = 0;
}

QString ProfileStore::makeUniqueId(const QString &name) const {
    const QString base = sanitizeSlug(name);
    auto exists = [&](const QString &candidate) {
        return std::any_of(m_users.cbegin(), m_users.cend(),
                           [&](const UserProfile &u) { return u.id == candidate; });
    };
    if (!exists(base))
        return base;
    for (int suffix = 2; suffix < 10000; ++suffix) {
        const QString candidate = base + QStringLiteral("-") + QString::number(suffix);
        if (!exists(candidate))
            return candidate;
    }
    return base + QStringLiteral("-") + QString::number(m_users.size() + 1);
}

bool ProfileStore::load(const QString &path, const QString &legacyProgressPath) {
    QFile file(path);
    if (file.open(QIODevice::ReadOnly)) {
        const QJsonObject root = QJsonDocument::fromJson(file.readAll()).object();
        const QJsonArray arr = root.value("users").toArray();
        QVector<UserProfile> loaded;
        loaded.reserve(arr.size());

        for (const QJsonValue &val : arr) {
            const QJsonObject obj = val.toObject();
            const QString name = obj.value("name").toString().trimmed();
            if (name.isEmpty())
                continue;
            UserProfile user;
            user.id = obj.value("id").toString().trimmed();
            if (user.id.isEmpty())
                user.id = sanitizeSlug(name);
            user.name = name;
            user.practiceMode = qBound(0, obj.value("mode").toInt(0), 5);
            user.modePosition = std::max(0, obj.value("position").toInt(0));
            user.dailyGoal = qBound(1, obj.value("dailyGoal").toInt(10), 200);
            user.versesCompleted = std::max(0, obj.value("versesCompleted").toInt(0));
            user.bestWpm = std::max(0, obj.value("bestWpm").toInt(0));

            const QJsonArray hist = obj.value("history").toArray();
            user.history.reserve(hist.size());
            for (const QJsonValue &hv : hist) {
                const QJsonObject ho = hv.toObject();
                SessionRecord rec;
                rec.date = ho.value("date").toString();
                rec.timestamp = ho.value("timestamp").toString();
                rec.reference = ho.value("reference").toString();
                rec.wpm = qBound(0, ho.value("wpm").toInt(0), 300);
                rec.accuracy = qBound(0, ho.value("accuracy").toInt(100), 100);
                rec.errors = std::max(0, ho.value("errors").toInt(0));
                rec.chars = std::max(0, ho.value("chars").toInt(0));
                if (!rec.date.isEmpty())
                    user.history.push_back(std::move(rec));
            }
            loaded.push_back(std::move(user));
        }

        if (!loaded.isEmpty()) {
            m_users = std::move(loaded);
            const QString activeId = root.value("activeUserId").toString();
            m_activeIndex = 0;
            for (int i = 0; i < m_users.size(); ++i) {
                if (m_users[i].id == activeId) {
                    m_activeIndex = i;
                    break;
                }
            }
            return true;
        }
    }

    // Migrate single-user progress.json when upgrading from the first version.
    m_users.clear();
    ensureDefaultUser();
    if (!legacyProgressPath.isEmpty()) {
        QFile legacy(legacyProgressPath);
        if (legacy.open(QIODevice::ReadOnly)) {
            const QJsonObject obj = QJsonDocument::fromJson(legacy.readAll()).object();
            if (!obj.isEmpty()) {
                UserProfile &user = m_users[0];
                user.practiceMode = qBound(0, obj.value("mode").toInt(0), 5);
                user.modePosition = std::max(0, obj.value("position").toInt(0));
                user.versesCompleted = std::max(0, obj.value("versesCompleted").toInt(0));
                user.bestWpm = std::max(0, obj.value("bestWpm").toInt(0));
                return true;
            }
        }
    }
    return false;
}

bool ProfileStore::save(const QString &path) const {
    if (path.isEmpty())
        return false;
    const QFileInfo info(path);
    QDir().mkpath(info.absolutePath());

    QJsonArray usersArr;
    for (const UserProfile &user : m_users) {
        QJsonObject obj;
        obj.insert("id", user.id);
        obj.insert("name", user.name);
        obj.insert("mode", user.practiceMode);
        obj.insert("position", user.modePosition);
        obj.insert("dailyGoal", user.dailyGoal);
        obj.insert("versesCompleted", user.versesCompleted);
        obj.insert("bestWpm", user.bestWpm);

        QJsonArray histArr;
        for (const SessionRecord &rec : user.history) {
            QJsonObject ho;
            ho.insert("date", rec.date);
            ho.insert("timestamp", rec.timestamp);
            ho.insert("reference", rec.reference);
            ho.insert("wpm", rec.wpm);
            ho.insert("accuracy", rec.accuracy);
            ho.insert("errors", rec.errors);
            ho.insert("chars", rec.chars);
            histArr.append(ho);
        }
        obj.insert("history", histArr);
        usersArr.append(obj);
    }

    QJsonObject root;
    root.insert("version", 1);
    root.insert("activeUserId", activeUser().id);
    root.insert("users", usersArr);

    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    file.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
    return file.commit();
}

bool ProfileStore::selectUser(int index) {
    if (index < 0 || index >= m_users.size())
        return false;
    m_activeIndex = index;
    return true;
}

int ProfileStore::addUser(const QString &name, int dailyGoal) {
    const QString cleaned = name.trimmed();
    if (cleaned.isEmpty())
        return -1;
    UserProfile user;
    user.id = makeUniqueId(cleaned);
    user.name = cleaned;
    user.modePosition = m_defaultPosition;
    user.dailyGoal = qBound(1, dailyGoal, 200);
    m_users.push_back(std::move(user));
    m_activeIndex = m_users.size() - 1;
    return m_activeIndex;
}

bool ProfileStore::renameUser(int index, const QString &name) {
    const QString cleaned = name.trimmed();
    if (cleaned.isEmpty() || index < 0 || index >= m_users.size())
        return false;
    m_users[index].name = cleaned;
    return true;
}

bool ProfileStore::deleteUser(int index) {
    // Keep at least one profile so the app always has an active learner.
    if (m_users.size() <= 1 || index < 0 || index >= m_users.size())
        return false;
    m_users.removeAt(index);
    if (m_activeIndex >= m_users.size())
        m_activeIndex = m_users.size() - 1;
    else if (m_activeIndex > index)
        --m_activeIndex;
    return true;
}

bool ProfileStore::setDailyGoal(int index, int goal) {
    if (index < 0 || index >= m_users.size())
        return false;
    m_users[index].dailyGoal = qBound(1, goal, 200);
    return true;
}

void ProfileStore::recordSession(int index, const SessionRecord &record) {
    if (index < 0 || index >= m_users.size())
        return;
    UserProfile &user = m_users[index];
    ++user.versesCompleted;
    if (record.wpm > user.bestWpm)
        user.bestWpm = record.wpm;
    user.history.push_back(record);
    if (user.history.size() > kMaxHistoryPerUser)
        user.history.remove(0, user.history.size() - kMaxHistoryPerUser);
}

int ProfileStore::todayVerses(int index, const QDate &today) const {
    if (index < 0 || index >= m_users.size())
        return 0;
    const QString todayStr = today.toString(Qt::ISODate);
    int count = 0;
    for (const SessionRecord &rec : m_users[index].history) {
        if (rec.date == todayStr)
            ++count;
    }
    return count;
}

int ProfileStore::averageWpm(int index) const {
    if (index < 0 || index >= m_users.size())
        return 0;
    const auto &hist = m_users[index].history;
    if (hist.isEmpty())
        return 0;
    double sum = 0.0;
    for (const SessionRecord &rec : hist)
        sum += rec.wpm;
    return static_cast<int>(std::lround(sum / hist.size()));
}

int ProfileStore::averageAccuracy(int index) const {
    if (index < 0 || index >= m_users.size())
        return 100;
    const auto &hist = m_users[index].history;
    if (hist.isEmpty())
        return 100;
    double sum = 0.0;
    for (const SessionRecord &rec : hist)
        sum += rec.accuracy;
    return qBound(0, static_cast<int>(std::lround(sum / hist.size())), 100);
}

int ProfileStore::streakDays(int index, const QDate &today) const {
    if (index < 0 || index >= m_users.size())
        return 0;
    QSet<QString> activeDates;
    for (const SessionRecord &rec : m_users[index].history)
        activeDates.insert(rec.date);
    if (activeDates.isEmpty())
        return 0;

    QDate cursor = today;
    if (!activeDates.contains(cursor.toString(Qt::ISODate))) {
        // If nothing has been typed today yet, preserve an active streak ending yesterday.
        cursor = cursor.addDays(-1);
        if (!activeDates.contains(cursor.toString(Qt::ISODate)))
            return 0;
    }

    int streak = 0;
    while (activeDates.contains(cursor.toString(Qt::ISODate))) {
        ++streak;
        cursor = cursor.addDays(-1);
    }
    return streak;
}

QVariantList ProfileStore::wpmSeries(int index, int maxPoints) const {
    QVariantList out;
    if (index < 0 || index >= m_users.size())
        return out;
    const auto &hist = m_users[index].history;
    const int start = std::max(0, static_cast<int>(hist.size()) - maxPoints);
    out.reserve(hist.size() - start);
    for (int i = start; i < hist.size(); ++i) {
        QVariantMap pt;
        pt.insert("label", hist[i].reference);
        pt.insert("date", hist[i].date);
        pt.insert("value", hist[i].wpm);
        out.push_back(pt);
    }
    return out;
}

QVariantList ProfileStore::accuracySeries(int index, int maxPoints) const {
    QVariantList out;
    if (index < 0 || index >= m_users.size())
        return out;
    const auto &hist = m_users[index].history;
    const int start = std::max(0, static_cast<int>(hist.size()) - maxPoints);
    out.reserve(hist.size() - start);
    for (int i = start; i < hist.size(); ++i) {
        QVariantMap pt;
        pt.insert("label", hist[i].reference);
        pt.insert("date", hist[i].date);
        pt.insert("value", hist[i].accuracy);
        out.push_back(pt);
    }
    return out;
}

QVariantList ProfileStore::dailySeries(int index, int days, const QDate &today) const {
    QVariantList out;
    if (index < 0 || index >= m_users.size() || days <= 0)
        return out;

    QHash<QString, int> counts;
    for (const SessionRecord &rec : m_users[index].history)
        counts[rec.date] += 1;

    out.reserve(days);
    const QLocale locale;
    for (int offset = days - 1; offset >= 0; --offset) {
        const QDate day = today.addDays(-offset);
        const QString iso = day.toString(Qt::ISODate);
        QVariantMap bar;
        bar.insert("date", iso);
        bar.insert("label", locale.toString(day, QStringLiteral("MMM d")));
        bar.insert("value", counts.value(iso, 0));
        out.push_back(bar);
    }
    return out;
}

QVariantList ProfileStore::recentSessions(int index, int maxItems) const {
    QVariantList out;
    if (index < 0 || index >= m_users.size())
        return out;
    const auto &hist = m_users[index].history;
    const int stop = std::max(0, static_cast<int>(hist.size()) - maxItems);
    out.reserve(hist.size() - stop);
    for (int i = hist.size() - 1; i >= stop; --i) {
        QVariantMap row;
        row.insert("reference", hist[i].reference);
        row.insert("date", hist[i].date);
        row.insert("wpm", hist[i].wpm);
        row.insert("accuracy", hist[i].accuracy);
        row.insert("errors", hist[i].errors);
        out.push_back(row);
    }
    return out;
}
