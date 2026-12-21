#pragma once

#include <QHash>
#include <QString>
#include <QVector>

// Loads and indexes the public-domain Berean Standard Bible (bsb.txt) into
// books, chapters, and practice-mode verse lists.
class Bible {
public:
    enum PracticeMode {
        Scripture = 0,
        ShortVerses = 1,
        HomeRowFocus = 2,
        SmoothFlow = 3,
        PunctuationAndCapitals = 4,
        PsalmsAndProverbs = 5,
    };

    struct Verse {
        QString reference;
        QString text;
        int bookIndex = 0;
        int chapter = 1;
        int verseNumber = 1;
    };

    struct BookInfo {
        QString name;
        int firstVerseIndex = 0;
        int verseCount = 0;
        QVector<int> chapterStartIndices; // index into m_verses for chapter (i + 1)
    };

    bool load(const QString &path, QString *errorMessage = nullptr);
    bool isLoaded() const { return !m_verses.isEmpty(); }

    const QVector<Verse> &verses() const { return m_verses; }
    const QVector<BookInfo> &books() const { return m_books; }
    const QVector<int> &modeIndices(int mode) const;

    int verseIndexForPassage(int bookIndex, int chapter) const;
    int defaultScripturePosition() const;

private:
    void buildModes();

    QVector<Verse> m_verses;
    QVector<BookInfo> m_books;
    QVector<QVector<int>> m_modes;
};
