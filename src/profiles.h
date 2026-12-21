#pragma once

#include <QDate>
#include <QString>
#include <QVariantList>
#include <QVector>

// Per-user passwordless profile and session history store for multi-user
// typing practice (families and classrooms).
class ProfileStore {
public:
    struct SessionRecord {
        QString date;      // YYYY-MM-DD (local date)
        QString timestamp; // ISO-8601 timestamp
        QString reference; // e.g. "Genesis 1:1"
        int wpm = 0;
        int accuracy = 100;
        int errors = 0;
        int chars = 0;
    };

    struct UserProfile {
        QString id;
        QString name;
        int practiceMode = 0;
        int modePosition = 0;
        int dailyGoal = 10;
        int versesCompleted = 0;
        int bestWpm = 0;
        QVector<SessionRecord> history;
    };

    ProfileStore();

    void setDefaultPosition(int position);
    bool load(const QString &path, const QString &legacyProgressPath = {});
    bool save(const QString &path) const;

    const QVector<UserProfile> &users() const { return m_users; }
    int activeIndex() const { return m_activeIndex; }
    const UserProfile &activeUser() const { return m_users[m_activeIndex]; }
    UserProfile &activeUser() { return m_users[m_activeIndex]; }

    bool selectUser(int index);
    int addUser(const QString &name, int dailyGoal = 10);
    bool renameUser(int index, const QString &name);
    bool deleteUser(int index);
    bool setDailyGoal(int index, int goal);
    void recordSession(int index, const SessionRecord &record);

    int todayVerses(int index, const QDate &today = QDate::currentDate()) const;
    int averageWpm(int index) const;
    int averageAccuracy(int index) const;
    int streakDays(int index, const QDate &today = QDate::currentDate()) const;
    QVariantList wpmSeries(int index, int maxPoints = 30) const;
    QVariantList accuracySeries(int index, int maxPoints = 30) const;
    QVariantList dailySeries(int index, int days = 14, const QDate &today = QDate::currentDate()) const;
    QVariantList recentSessions(int index, int maxItems = 25) const;

private:
    void ensureDefaultUser();
    QString makeUniqueId(const QString &name) const;

    QVector<UserProfile> m_users;
    int m_activeIndex = 0;
    int m_defaultPosition = 0;
};
