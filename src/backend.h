#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QVariantList>

#include "bible.h"
#include "profiles.h"
#include "qwerty.h"

// Owns typing session state, Berean Standard Bible navigation, WPM/accuracy
// calculation, live QWERTY finger guidance, and multi-user progress tracking.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loaded READ loaded NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)
    Q_PROPERTY(QString verseReference READ verseReference NOTIFY stateChanged)
    Q_PROPERTY(QString verseText READ verseText NOTIFY stateChanged)
    Q_PROPERTY(QString typedText READ typedText NOTIFY typingChanged)
    Q_PROPERTY(int cursorIndex READ cursorIndex NOTIFY typingChanged)
    Q_PROPERTY(bool completed READ completed NOTIFY typingChanged)
    Q_PROPERTY(bool hasError READ hasError NOTIFY typingChanged)
    Q_PROPERTY(bool lastKeyCorrect READ lastKeyCorrect NOTIFY typingChanged)
    Q_PROPERTY(QString lastKeyId READ lastKeyId NOTIFY typingChanged)
    Q_PROPERTY(int keyEventCounter READ keyEventCounter NOTIFY typingChanged)
    Q_PROPERTY(QString targetKeyId READ targetKeyId NOTIFY typingChanged)
    Q_PROPERTY(QString targetDisplayChar READ targetDisplayChar NOTIFY typingChanged)
    Q_PROPERTY(int targetFinger READ targetFinger NOTIFY typingChanged)
    Q_PROPERTY(bool targetNeedsShift READ targetNeedsShift NOTIFY typingChanged)
    Q_PROPERTY(QString targetShiftKeyId READ targetShiftKeyId NOTIFY typingChanged)
    Q_PROPERTY(int targetShiftFinger READ targetShiftFinger NOTIFY typingChanged)
    Q_PROPERTY(QString targetHomeKeyId READ targetHomeKeyId NOTIFY typingChanged)
    Q_PROPERTY(int wpm READ wpm NOTIFY typingChanged)
    Q_PROPERTY(int accuracy READ accuracy NOTIFY typingChanged)
    Q_PROPERTY(int errorCount READ errorCount NOTIFY typingChanged)
    Q_PROPERTY(int versesCompleted READ versesCompleted NOTIFY statsChanged)
    Q_PROPERTY(int bestWpm READ bestWpm NOTIFY statsChanged)
    Q_PROPERTY(int practiceMode READ practiceMode NOTIFY stateChanged)
    Q_PROPERTY(int currentVersePosition READ currentVersePosition NOTIFY stateChanged)
    Q_PROPERTY(int totalVersesInMode READ totalVersesInMode NOTIFY stateChanged)
    Q_PROPERTY(int currentBookIndex READ currentBookIndex NOTIFY stateChanged)
    Q_PROPERTY(int currentChapter READ currentChapter NOTIFY stateChanged)
    Q_PROPERTY(QVariantList books READ books NOTIFY stateChanged)

    // Multi-user profiles and progress analytics.
    Q_PROPERTY(QString activeUserName READ activeUserName NOTIFY usersChanged)
    Q_PROPERTY(int activeUserIndex READ activeUserIndex NOTIFY usersChanged)
    Q_PROPERTY(QVariantList users READ users NOTIFY usersChanged)
    Q_PROPERTY(int todayVerses READ todayVerses NOTIFY statsChanged)
    Q_PROPERTY(int dailyGoal READ dailyGoal NOTIFY statsChanged)
    Q_PROPERTY(int averageWpm READ averageWpm NOTIFY statsChanged)
    Q_PROPERTY(int averageAccuracy READ averageAccuracy NOTIFY statsChanged)
    Q_PROPERTY(int streakDays READ streakDays NOTIFY statsChanged)
    Q_PROPERTY(QVariantList wpmSeries READ wpmSeries NOTIFY statsChanged)
    Q_PROPERTY(QVariantList accuracySeries READ accuracySeries NOTIFY statsChanged)
    Q_PROPERTY(QVariantList dailySeries READ dailySeries NOTIFY statsChanged)
    Q_PROPERTY(QVariantList recentSessions READ recentSessions NOTIFY statsChanged)

public:
    explicit Backend(const QString &biblePath = {}, const QString &statePath = {}, QObject *parent = nullptr);

    bool loaded() const { return m_bible.isLoaded(); }
    QString errorMessage() const { return m_errorMessage; }
    QString verseReference() const;
    QString verseText() const;
    QString typedText() const { return m_typedText; }
    int cursorIndex() const { return m_typedText.size(); }
    bool completed() const { return m_completed; }
    bool hasError() const { return m_hasError; }
    bool lastKeyCorrect() const { return m_lastKeyCorrect; }
    QString lastKeyId() const { return m_lastKeyId; }
    int keyEventCounter() const { return m_keyEventCounter; }

    QString targetKeyId() const { return m_targetGuide.keyId; }
    QString targetDisplayChar() const { return m_targetGuide.displayChar; }
    int targetFinger() const { return m_targetGuide.finger; }
    bool targetNeedsShift() const { return m_targetGuide.needsShift; }
    QString targetShiftKeyId() const { return m_targetGuide.shiftKeyId; }
    int targetShiftFinger() const { return m_targetGuide.shiftFinger; }
    QString targetHomeKeyId() const { return m_targetGuide.homeKeyId; }

    int wpm() const { return m_wpm; }
    int accuracy() const;
    int errorCount() const { return m_errorCount; }
    int versesCompleted() const { return m_profiles.activeUser().versesCompleted; }
    int bestWpm() const { return m_profiles.activeUser().bestWpm; }
    int practiceMode() const { return m_practiceMode; }
    int currentVersePosition() const { return m_modePosition + 1; }
    int totalVersesInMode() const { return m_bible.modeIndices(m_practiceMode).size(); }
    int currentBookIndex() const;
    int currentChapter() const;
    QVariantList books() const { return m_booksModel; }

    QString activeUserName() const { return m_profiles.activeUser().name; }
    int activeUserIndex() const { return m_profiles.activeIndex(); }
    QVariantList users() const;
    int todayVerses() const { return m_profiles.todayVerses(m_profiles.activeIndex()); }
    int dailyGoal() const { return m_profiles.activeUser().dailyGoal; }
    int averageWpm() const { return m_profiles.averageWpm(m_profiles.activeIndex()); }
    int averageAccuracy() const { return m_profiles.averageAccuracy(m_profiles.activeIndex()); }
    int streakDays() const { return m_profiles.streakDays(m_profiles.activeIndex()); }
    QVariantList wpmSeries() const { return m_profiles.wpmSeries(m_profiles.activeIndex()); }
    QVariantList accuracySeries() const { return m_profiles.accuracySeries(m_profiles.activeIndex()); }
    QVariantList dailySeries() const { return m_profiles.dailySeries(m_profiles.activeIndex()); }
    QVariantList recentSessions() const { return m_profiles.recentSessions(m_profiles.activeIndex()); }

    Q_INVOKABLE void typeText(const QString &text);
    Q_INVOKABLE void backspace();
    Q_INVOKABLE void restartVerse();
    Q_INVOKABLE void nextVerse();
    Q_INVOKABLE void previousVerse();
    Q_INVOKABLE void randomVerse();
    Q_INVOKABLE void setPracticeMode(int mode);
    Q_INVOKABLE void selectPassage(int bookIndex, int chapter);

    Q_INVOKABLE void selectUser(int index);
    Q_INVOKABLE bool addUser(const QString &name, int dailyGoal = 10);
    Q_INVOKABLE bool renameUser(int index, const QString &name);
    Q_INVOKABLE bool deleteUser(int index);
    Q_INVOKABLE void setDailyGoal(int goal);
    Q_INVOKABLE void setUserDailyGoal(int index, int goal);

signals:
    void stateChanged();
    void typingChanged();
    void statsChanged();
    void usersChanged();

private:
    int currentGlobalVerseIndex() const;
    void applyActiveProfile();
    void syncActiveProfilePosition();
    void resetTypingState();
    void updateErrorState();
    void updateTargetGuide();
    void updateWpm();
    void saveProfiles() const;

    Bible m_bible;
    ProfileStore m_profiles;
    QString m_statePath;
    QString m_errorMessage;
    QVariantList m_booksModel;

    int m_practiceMode = Bible::Scripture;
    int m_modePosition = 0;

    QString m_typedText;
    bool m_completed = false;
    bool m_hasError = false;
    bool m_lastKeyCorrect = true;
    QString m_lastKeyId;
    int m_keyEventCounter = 0;

    Qwerty::KeyGuide m_targetGuide;

    QElapsedTimer m_timer;
    bool m_timerRunning = false;
    int m_totalKeystrokes = 0;
    int m_correctKeystrokes = 0;
    int m_errorCount = 0;
    int m_wpm = 0;
};
