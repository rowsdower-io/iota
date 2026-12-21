#include "qwerty.h"

namespace {

struct KeyEntry {
    char unshifted;
    char shifted;
    const char *keyId;
    Qwerty::Finger finger;
};

// Standard US QWERTY 5-row physical key assignments. Opposite-hand Shift is
// chosen from whether the primary finger belongs to the left or right hand.
constexpr KeyEntry kKeys[] = {
    // Number row
    {'`', '~', "`", Qwerty::LeftPinky},
    {'1', '!', "1", Qwerty::LeftPinky},
    {'2', '@', "2", Qwerty::LeftRing},
    {'3', '#', "3", Qwerty::LeftMiddle},
    {'4', '$', "4", Qwerty::LeftIndex},
    {'5', '%', "5", Qwerty::LeftIndex},
    {'6', '^', "6", Qwerty::RightIndex},
    {'7', '&', "7", Qwerty::RightIndex},
    {'8', '*', "8", Qwerty::RightMiddle},
    {'9', '(', "9", Qwerty::RightRing},
    {'0', ')', "0", Qwerty::RightPinky},
    {'-', '_', "-", Qwerty::RightPinky},
    {'=', '+', "=", Qwerty::RightPinky},

    // Top row
    {'q', 'Q', "q", Qwerty::LeftPinky},
    {'w', 'W', "w", Qwerty::LeftRing},
    {'e', 'E', "e", Qwerty::LeftMiddle},
    {'r', 'R', "r", Qwerty::LeftIndex},
    {'t', 'T', "t", Qwerty::LeftIndex},
    {'y', 'Y', "y", Qwerty::RightIndex},
    {'u', 'U', "u", Qwerty::RightIndex},
    {'i', 'I', "i", Qwerty::RightMiddle},
    {'o', 'O', "o", Qwerty::RightRing},
    {'p', 'P', "p", Qwerty::RightPinky},
    {'[', '{', "[", Qwerty::RightPinky},
    {']', '}', "]", Qwerty::RightPinky},
    {'\\', '|', "\\", Qwerty::RightPinky},

    // Home row
    {'a', 'A', "a", Qwerty::LeftPinky},
    {'s', 'S', "s", Qwerty::LeftRing},
    {'d', 'D', "d", Qwerty::LeftMiddle},
    {'f', 'F', "f", Qwerty::LeftIndex},
    {'g', 'G', "g", Qwerty::LeftIndex},
    {'h', 'H', "h", Qwerty::RightIndex},
    {'j', 'J', "j", Qwerty::RightIndex},
    {'k', 'K', "k", Qwerty::RightMiddle},
    {'l', 'L', "l", Qwerty::RightRing},
    {';', ':', ";", Qwerty::RightPinky},
    {'\'', '"', "'", Qwerty::RightPinky},

    // Bottom row
    {'z', 'Z', "z", Qwerty::LeftPinky},
    {'x', 'X', "x", Qwerty::LeftRing},
    {'c', 'C', "c", Qwerty::LeftMiddle},
    {'v', 'V', "v", Qwerty::LeftIndex},
    {'b', 'B', "b", Qwerty::LeftIndex},
    {'n', 'N', "n", Qwerty::RightIndex},
    {'m', 'M', "m", Qwerty::RightIndex},
    {',', '<', ",", Qwerty::RightMiddle},
    {'.', '>', ".", Qwerty::RightRing},
    {'/', '?', "/", Qwerty::RightPinky},
};

} // namespace

QString Qwerty::homeKeyForFinger(int finger) {
    switch (finger) {
    case LeftPinky:
        return "a";
    case LeftRing:
        return "s";
    case LeftMiddle:
        return "d";
    case LeftIndex:
        return "f";
    case LeftThumb:
    case RightThumb:
        return "space";
    case RightIndex:
        return "j";
    case RightMiddle:
        return "k";
    case RightRing:
        return "l";
    case RightPinky:
        return ";";
    default:
        return {};
    }
}

Qwerty::KeyGuide Qwerty::guideForChar(QChar ch) {
    KeyGuide guide;
    if (ch == ' ') {
        guide.keyId = "space";
        guide.displayChar = "Space";
        guide.finger = RightThumb;
        guide.homeKeyId = "space";
        return guide;
    }
    if (ch == '\n' || ch == '\r') {
        guide.keyId = "enter";
        guide.displayChar = "Enter";
        guide.finger = RightPinky;
        guide.homeKeyId = ";";
        return guide;
    }
    if (ch == '\b') {
        guide.keyId = "backspace";
        guide.displayChar = "Backspace";
        guide.finger = RightPinky;
        guide.homeKeyId = ";";
        return guide;
    }

    const ushort u = ch.unicode();
    if (u >= 128)
        return guide;
    const char c = static_cast<char>(u);

    for (const KeyEntry &entry : kKeys) {
        if (c == entry.unshifted || c == entry.shifted) {
            guide.keyId = QString::fromLatin1(entry.keyId);
            guide.displayChar = QString(ch);
            guide.finger = entry.finger;
            guide.homeKeyId = homeKeyForFinger(entry.finger);
            if (c == entry.shifted) {
                guide.needsShift = true;
                const bool leftHand = entry.finger <= LeftIndex;
                guide.shiftKeyId = leftHand ? "shift_r" : "shift_l";
                guide.shiftFinger = leftHand ? RightPinky : LeftPinky;
            }
            return guide;
        }
    }
    return guide;
}

QString Qwerty::normalizeVerseText(const QString &raw) {
    QString out;
    out.reserve(raw.size());
    bool lastWasSpace = true;

    for (const QChar ch : raw) {
        switch (ch.unicode()) {
        case 0x201C: // “
        case 0x201D: // ”
            out.append('"');
            lastWasSpace = false;
            break;
        case 0x2018: // ‘
        case 0x2019: // ’
            out.append('\'');
            lastWasSpace = false;
            break;
        case 0x2014: // —
        case 0x2013: // –
            out.append('-');
            lastWasSpace = false;
            break;
        case 0x2026: // …
            out.append("...");
            lastWasSpace = false;
            break;
        case 0x00A0: // non-breaking space
        case '\t':
        case '\r':
        case '\n':
        case ' ':
            if (!lastWasSpace) {
                out.append(' ');
                lastWasSpace = true;
            }
            break;
        default:
            if (ch.unicode() >= 32 && ch.unicode() < 127) {
                out.append(ch);
                lastWasSpace = false;
            }
            break;
        }
    }

    if (out.endsWith(' '))
        out.chop(1);
    return out;
}

bool Qwerty::isHomeRowChar(QChar ch) {
    const QChar low = ch.toLower();
    static const QString kHome = QStringLiteral("asdfghjkl;'");
    return kHome.contains(low);
}

bool Qwerty::isPunctuationOrDigit(QChar ch) {
    return ch.isDigit() || (!ch.isLetter() && !ch.isSpace());
}
