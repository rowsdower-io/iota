#pragma once

#include <QChar>
#include <QString>

// US QWERTY touch-typing key and finger map, plus verse punctuation
// normalization so every character in the Berean Standard Bible can be typed
// on a standard QWERTY keyboard.
class Qwerty {
public:
    enum Finger {
        None = -1,
        LeftPinky = 0,
        LeftRing = 1,
        LeftMiddle = 2,
        LeftIndex = 3,
        LeftThumb = 4,
        RightThumb = 5,
        RightIndex = 6,
        RightMiddle = 7,
        RightRing = 8,
        RightPinky = 9,
    };

    struct KeyGuide {
        QString keyId;
        QString displayChar;
        int finger = None;
        bool needsShift = false;
        QString shiftKeyId;
        int shiftFinger = None;
        QString homeKeyId;
    };

    static KeyGuide guideForChar(QChar ch);
    static QString homeKeyForFinger(int finger);
    static QString normalizeVerseText(const QString &raw);
    static bool isHomeRowChar(QChar ch);
    static bool isPunctuationOrDigit(QChar ch);
};
