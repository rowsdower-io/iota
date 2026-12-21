#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "bible.h"
#include "profiles.h"
#include "qwerty.h"
#include "theme.h"
#include "translator.h"

namespace {

bool write(const QString &path, const QByteArray &contents) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
}

int lines(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll().count('\n') : 0;
}

// The window's item with this objectName. What a Repeater, ListView or Loader
// makes isn't a QObject child of the window, so findChild never finds it; walk
// the items instead. Popups aren't items: find those with findChild.
QQuickItem *item(QQuickItem *from, const QString &name) {
    for (auto *child : from->childItems()) {
        if (child->objectName() == name)
            return child;
        if (auto *found = item(child, name))
            return found;
    }
    return nullptr;
}

// A hyprctl that answers with response.json beside it and counts its calls.
QString fakeHyprctl(const QString &directory) {
    const QString command = directory + "/hyprctl";
    write(command, "#!/bin/bash\necho >> '" + directory.toUtf8() + "/calls'\ncat '" + directory.toUtf8()
                       + "/response.json'\n");
    QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return command;
}

QJsonObject readCatalog(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
}

// The placeholders in a text, sorted: %1 to %99, and the count (%n, %Ln).
QStringList placeholders(const QString &text) {
    static const QRegularExpression placeholder("%L?(?:[1-9][0-9]?|n)");
    QStringList found;
    for (auto it = placeholder.globalMatch(text); it.hasNext();)
        found << it.next().captured();
    found.sort();
    return found;
}

// Every text the sources hand to qsTr() or tr(), and whether a call passes it
// a count. It walks the code a token at a time, so a string never hides a
// comment or the other way round, C++'s adjacent literals join, and QML's
// single quotes count. A text that isn't a literal can't be in a catalog.
QMap<QString, bool> translatables(const QString &folder, QStringList *problems) {
    QMap<QString, bool> found;
    for (const QFileInfo &info : QDir(folder).entryInfoList({"*.qml", "*.js", "*.cpp", "*.h"}, QDir::Files)) {
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QString code = QString::fromUtf8(file.readAll());
        qsizetype i = 0;
        auto literal = [&](QString *text) {
            const QChar quote = code[i++];
            for (; i < code.size() && code[i] != quote; ++i) {
                if (code[i] == '\\' && i + 1 < code.size()) {
                    const QChar escaped = code[++i];
                    const int digits = escaped == 'u' ? 4 : escaped == 'x' ? 2 : 0;
                    bool hex = false;
                    const ushort unit = code.mid(i + 1, digits).toUShort(&hex, 16);
                    if (digits && hex) {
                        *text += QChar(unit);
                        i += digits;
                    } else {
                        *text += escaped == 'n' ? QChar('\n') : escaped == 't' ? QChar('\t') : escaped;
                    }
                } else {
                    *text += code[i];
                }
            }
            ++i;
        };
        auto skipSpace = [&] {
            while (i < code.size() && code[i].isSpace())
                ++i;
        };
        while (i < code.size()) {
            const QChar c = code[i];
            if (code.mid(i, 2) == "//") {
                i = code.indexOf('\n', i);
                if (i < 0)
                    break;
            } else if (code.mid(i, 2) == "/*") {
                i = code.indexOf("*/", i + 2);
                if (i < 0)
                    break;
                i += 2;
            } else if (c == '"' || c == '\'') {
                QString skipped;
                literal(&skipped);
            } else if (c.isLetter() || c == '_') {
                const qsizetype start = i;
                while (i < code.size() && (code[i].isLetterOrNumber() || code[i] == '_'))
                    ++i;
                const QString word = code.mid(start, i - start);
                skipSpace();
                if ((word != "qsTr" && word != "tr") || i >= code.size() || code[i] != '(')
                    continue;
                ++i;
                skipSpace();
                if (i >= code.size() || (code[i] != '"' && code[i] != '\'')) {
                    *problems << info.fileName() + ": not a literal: " + code.mid(start, 40);
                    continue;
                }
                QString text;
                do {
                    literal(&text);
                    skipSpace();
                } while (i < code.size() && code[i] == '"');
                // The arguments after the text, to the call's closing parenthesis.
                int depth = 0, commas = 0;
                while (i < code.size()) {
                    const QChar d = code[i];
                    if (d == '"' || d == '\'') {
                        QString skipped;
                        literal(&skipped);
                        continue;
                    }
                    if (d == '(' || d == '[' || d == '{')
                        ++depth;
                    else if ((d == ')' || d == ']' || d == '}') && depth-- == 0)
                        break;
                    else if (d == ',' && depth == 0)
                        ++commas;
                    ++i;
                }
                found[text] = found.value(text) || commas >= 2;
            } else {
                ++i;
            }
        }
    }
    return found;
}

QString writeSampleBsb(const QString &directory) {
    const QString path = directory + "/sample_bsb.txt";
    write(path,
          "\xEF\xBB\xBFHeader line 1\n"
          "Header line 2\n"
          "Verse\tBerean Standard Bible\n"
          "Genesis 1:1\tIn the light.\n"
          "Genesis 1:2\t\n"
          "Genesis 1:3\tAnd God said, \xE2\x80\x9CLet there be light,\xE2\x80\x9D and there was light.\n"
          "Psalms 23:1\tThe LORD is my shepherd; I shall not want.\n");
    return path;
}

} // namespace

class IotaTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); }

    void qwertyGuidesAndNormalizes() {
        QVERIFY(Qwerty::guideForChar('f').keyId == "f" && Qwerty::guideForChar('f').finger == Qwerty::LeftIndex
                && !Qwerty::guideForChar('f').needsShift && Qwerty::guideForChar('f').homeKeyId == "f");
        QVERIFY(Qwerty::guideForChar('I').keyId == "i" && Qwerty::guideForChar('I').finger == Qwerty::RightMiddle
                && Qwerty::guideForChar('I').needsShift && Qwerty::guideForChar('I').shiftKeyId == "shift_l"
                && Qwerty::guideForChar('I').shiftFinger == Qwerty::LeftPinky
                && Qwerty::guideForChar('I').homeKeyId == "k");
        QVERIFY(Qwerty::guideForChar('T').keyId == "t" && Qwerty::guideForChar('T').finger == Qwerty::LeftIndex
                && Qwerty::guideForChar('T').needsShift && Qwerty::guideForChar('T').shiftKeyId == "shift_r"
                && Qwerty::guideForChar('T').shiftFinger == Qwerty::RightPinky
                && Qwerty::guideForChar('T').homeKeyId == "f");
        QVERIFY(Qwerty::guideForChar(' ').keyId == "space" && Qwerty::guideForChar(' ').finger == Qwerty::RightThumb
                && !Qwerty::guideForChar(' ').needsShift);
        QCOMPARE(Qwerty::normalizeVerseText(QString::fromUtf8("  \xE2\x80\x9CLet\xE2\x80\x99s go\xE2\x80\x9D\xE2\x80\x94now\xE2\x80\xA6  ")),
                 QString("\"Let's go\"-now..."));
    }

    void bibleLoadsBundledBsb() {
        Bible bible;
        QString error;
        QVERIFY2(bible.load(":/bsb.txt", &error), qPrintable(error));
        QCOMPARE(bible.books().size(), 66);
        QVERIFY(bible.verses().size() > 31000);
        QCOMPARE(bible.verses().first().reference, QString("Genesis 1:1"));
        QCOMPARE(bible.verses().first().text, QString("In the beginning God created the heavens and the earth."));
        // Default starting passage is John 1:1 for both initial and new users.
        const int johnIdx = bible.defaultScripturePosition();
        QCOMPARE(bible.verses()[johnIdx].reference, QString("John 1:1"));
        QCOMPARE(bible.verses()[johnIdx].text,
                 QString("In the beginning was the Word, and the Word was with God, and the Word was God."));

        QTemporaryDir dir;
        Backend fresh({}, dir.filePath("profiles.json"));
        QCOMPARE(fresh.verseReference(), QString("John 1:1"));
        QVERIFY(fresh.addUser("Luke", 10));
        QCOMPARE(fresh.verseReference(), QString("John 1:1"));
        // Every mode has verses ready to type.
        for (int mode = 0; mode <= Bible::PsalmsAndProverbs; ++mode)
            QVERIFY(!bible.modeIndices(mode).isEmpty());
    }

    void backendTypingAccuracyAndPersistence() {
        QTemporaryDir dir;
        const QString bsb = writeSampleBsb(dir.path());
        const QString state = dir.path() + "/state/progress.json";

        Backend backend(bsb, state);
        QVERIFY(backend.loaded());
        QCOMPARE(backend.verseReference(), QString("Genesis 1:1"));
        QCOMPARE(backend.verseText(), QString("In the light."));
        QCOMPARE(backend.targetKeyId(), QString("i"));
        QCOMPARE(backend.targetNeedsShift(), true);
        QCOMPARE(backend.targetShiftKeyId(), QString("shift_l"));

        // Wrong keys still advance the cursor like normal typing and must be
        // backspaced to fix before the verse can complete.
        backend.typeText("x");
        QCOMPARE(backend.cursorIndex(), 1);
        QCOMPARE(backend.typedText(), QString("x"));
        QCOMPARE(backend.hasError(), true);
        QCOMPARE(backend.lastKeyCorrect(), false);
        QCOMPARE(backend.lastKeyId(), QString("x"));
        QCOMPARE(backend.targetKeyId(), QString("backspace"));
        QCOMPARE(backend.targetFinger(), int(Qwerty::RightPinky));
        QCOMPARE(backend.errorCount(), 1);
        QCOMPARE(backend.accuracy(), 0);

        // Typing past a mistake keeps advancing, but Backspace clears it.
        backend.typeText("n");
        QCOMPARE(backend.cursorIndex(), 2);
        QCOMPARE(backend.hasError(), true);
        backend.backspace();
        backend.backspace();
        QCOMPARE(backend.cursorIndex(), 0);
        QCOMPARE(backend.hasError(), false);
        QCOMPARE(backend.targetKeyId(), QString("i"));

        // Completing all positions with an error still blocks completion until backspaced.
        backend.typeText("In the light!");
        QCOMPARE(backend.cursorIndex(), 13);
        QVERIFY(backend.hasError());
        QVERIFY(!backend.completed());
        QCOMPARE(backend.targetKeyId(), QString("backspace"));

        backend.backspace();
        QVERIFY(!backend.hasError());
        QCOMPARE(backend.targetKeyId(), QString("."));
        backend.typeText(".");
        QVERIFY(backend.completed());
        QCOMPARE(backend.versesCompleted(), 1);
        QCOMPARE(backend.targetKeyId(), QString("enter"));

        // Advance and verify state reloads cleanly from disk.
        backend.nextVerse();
        QCOMPARE(backend.verseReference(), QString("Genesis 1:3"));
        QCOMPARE(backend.verseText(), QString("And God said, \"Let there be light,\" and there was light."));

        Backend reloaded(bsb, state);
        QCOMPARE(reloaded.verseReference(), QString("Genesis 1:3"));
        QCOMPARE(reloaded.versesCompleted(), 1);
    }

    void backendModesAndMissingFile() {
        QTemporaryDir dir;
        const QString bsb = writeSampleBsb(dir.path());
        const QString state = dir.path() + "/progress.json";

        Backend backend(bsb, state);
        backend.selectPassage(1, 23);
        QCOMPARE(backend.verseReference(), QString("Psalms 23:1"));
        backend.setPracticeMode(Bible::PsalmsAndProverbs);
        QCOMPARE(backend.verseReference(), QString("Psalms 23:1"));
        backend.setPracticeMode(Bible::Scripture);
        backend.previousVerse();
        QCOMPARE(backend.verseReference(), QString("Psalms 23:1"));

        Backend missing(dir.path() + "/does-not-exist.txt", state);
        QVERIFY(!missing.loaded());
        QVERIFY(!missing.errorMessage().isEmpty());
    }

    void profileStoreTracksUsersAndAnalytics() {
        QTemporaryDir dir;
        ProfileStore store;
        QCOMPARE(store.users().size(), 1);
        QCOMPARE(store.activeUser().name, QString("Default"));
        QVERIFY(!store.deleteUser(0));

        QCOMPARE(store.addUser("Emma", 15), 1);
        QCOMPARE(store.activeIndex(), 1);
        QCOMPARE(store.activeUser().dailyGoal, 15);

        ProfileStore::SessionRecord r1{"2026-12-19", "2026-12-19T10:00:00", "Genesis 1:1", 30, 91, 2, 55};
        ProfileStore::SessionRecord r2{"2026-12-20", "2026-12-20T09:00:00", "Genesis 1:2", 40, 95, 1, 60};
        ProfileStore::SessionRecord r3{"2026-12-20", "2026-12-20T09:05:00", "Genesis 1:3", 50, 99, 0, 50};
        store.recordSession(1, r1);
        store.recordSession(1, r2);
        store.recordSession(1, r3);

        const QDate today(2026, 12, 20);
        QCOMPARE(store.todayVerses(1, today), 2);
        QCOMPARE(store.streakDays(1, today), 2);
        QCOMPARE(store.averageWpm(1), 40);
        QCOMPARE(store.averageAccuracy(1), 95);
        QCOMPARE(store.wpmSeries(1).size(), 3);
        QCOMPARE(store.accuracySeries(1).size(), 3);
        QCOMPARE(store.dailySeries(1, 14, today).size(), 14);
        QCOMPARE(store.recentSessions(1).first().toMap().value("reference").toString(), QString("Genesis 1:3"));

        const QString path = dir.filePath("profiles.json");
        QVERIFY(store.save(path));

        ProfileStore loaded;
        QVERIFY(loaded.load(path));
        QCOMPARE(loaded.users().size(), 2);
        QCOMPARE(loaded.activeUser().name, QString("Emma"));
        QCOMPARE(loaded.activeUser().history.size(), 3);
        QCOMPARE(loaded.todayVerses(1, today), 2);

        // Deleting Emma switches cleanly back to Default.
        QVERIFY(loaded.deleteUser(1));
        QCOMPARE(loaded.users().size(), 1);
        QCOMPARE(loaded.activeUser().name, QString("Default"));
    }

    void backendIsolatesProgressPerUser() {
        QTemporaryDir dir;
        const QString bsb = writeSampleBsb(dir.path());
        const QString state = dir.filePath("profiles.json");

        Backend backend(bsb, state);
        QCOMPARE(backend.activeUserName(), QString("Default"));
        QVERIFY(backend.addUser("Noah", 12));
        QCOMPARE(backend.activeUserName(), QString("Noah"));
        QCOMPARE(backend.dailyGoal(), 12);

        // Noah completes Genesis 1:1 and moves to Genesis 1:3.
        backend.typeText("In the light.");
        QVERIFY(backend.completed());
        QCOMPARE(backend.todayVerses(), 1);
        QCOMPARE(backend.versesCompleted(), 1);
        QCOMPARE(backend.wpmSeries().size(), 1);
        backend.nextVerse();
        QCOMPARE(backend.verseReference(), QString("Genesis 1:3"));

        // Add Emma: she starts fresh at Genesis 1:1 with zero verses completed.
        QVERIFY(backend.addUser("Emma", 20));
        QCOMPARE(backend.activeUserName(), QString("Emma"));
        QCOMPARE(backend.verseReference(), QString("Genesis 1:1"));
        QCOMPARE(backend.versesCompleted(), 0);
        QCOMPARE(backend.todayVerses(), 0);
        QCOMPARE(backend.dailyGoal(), 20);

        // Switching back to Noah restores his exact verse and stats.
        backend.selectUser(1);
        QCOMPARE(backend.activeUserName(), QString("Noah"));
        QCOMPARE(backend.verseReference(), QString("Genesis 1:3"));
        QCOMPARE(backend.versesCompleted(), 1);
        QCOMPARE(backend.todayVerses(), 1);
    }

    void themeFallsBack() {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QColor("black"));
        QVERIFY(!theme.light());
        QCOMPARE(theme.radius(), 0);
    }

    void themeReadsThePalette() {
        QTemporaryDir dir;
        QVERIFY(QDir(dir.path()).mkpath("theme"));
        QVERIFY(write(dir.path() + "/theme/colors.toml", "mode = \"light\"\n"
                                                         "theme_type = \"dark\"\n"
                                                         "accent = \"#112233\"\n"
                                                         "bg = #fafafa # paper\n"
                                                         "foreground = '#202020'\n"
                                                         "color1 = \"#aa0000\"\n"));

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#112233"));
        QCOMPARE(theme.accentForeground(), QColor("white"));
        QCOMPARE(theme.background(), QColor("#fafafa"));
        QCOMPARE(theme.foreground(), QColor("#202020"));
        QCOMPARE(theme.colors().value("red").value<QColor>(), QColor("#aa0000"));
        QVERIFY(theme.light());
    }

    void themeAsksHyprlandAgainOnlyWhenItReloads() {
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));

        Theme theme(dir.path(), nullptr, command, events.fullServerName());
        QTRY_VERIFY(events.hasPendingConnections());
        QLocalSocket *hyprland = events.nextPendingConnection();
        QTRY_COMPARE(lines(hypr.filePath("calls")), 2);
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":10}"));
        QTest::qWait(300);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        hyprland->write("activewindow>>kitty,~\nconfigrel");
        hyprland->flush();
        QTest::qWait(100);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        hyprland->write("oaded>>\n");
        QTRY_COMPARE(theme.radius(), 10);
        QCOMPARE(lines(hypr.filePath("calls")), 3);
    }

    void themeReachesHyprlandOnceItListens() {
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        Theme theme(dir.path(), nullptr, command, hypr.filePath("events.sock"));
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":8}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));
        QTRY_VERIFY_WITH_TIMEOUT(events.hasPendingConnections(), 5000);
        QTRY_COMPARE(theme.radius(), 8);
    }

    void translatorFallsBackToEnglish() {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "pt-BR\n"));
        QVERIFY(write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})"));
        QVERIFY(write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorSeesAFirstPick() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/da.json", R"({"Save": "Gem"})"));
        Translator translator(dir.path() + "/omarchy/language", dir.path());
        QVERIFY(QDir(dir.path()).mkpath("omarchy"));
        QVERIFY(write(dir.path() + "/omarchy/language", "da\n"));
        QTRY_COMPARE(translator.translate("Main", "Save"), QString("Gem"));
    }

    void translatorPicksPluralForms() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "ru\n"));
        QVERIFY(write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"},
                                                   "%n files": {"one": "%n file", "other": "%n files"}})"));
        QVERIFY(write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        QCOMPARE(translator.translate("Main", "%n files", nullptr, 21), QString("%n files"));
    }

    void englishCatalogListsEveryString() {
        const QString sources = QFileInfo(QFINDTESTDATA("../src/Main.qml")).absolutePath();
        QStringList problems;
        const QMap<QString, bool> used = translatables(sources, &problems);
        const QJsonObject english = readCatalog(sources + "/i18n/en.json");
        for (auto it = used.begin(); it != used.end(); ++it) {
            const QJsonValue value = english.value(it.key());
            if (value.isUndefined())
                problems << "missing from en.json: " + it.key();
            else if (it.value() && (value.toObject().keys() != QStringList{"one", "other"}
                                    || value.toObject().value("other").toString() != it.key()))
                problems << "counted, so needs its one and other forms: " + it.key();
            else if (!it.value() && value.toString() != it.key())
                problems << "should be itself: " + it.key();
        }
        for (const QString &key : english.keys())
            if (!used.contains(key))
                problems << "in en.json but no source translates it: " + key;
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void catalogsMatchTheEnglishOne() {
        const QString folder = QFileInfo(QFINDTESTDATA("../src/i18n/en.json")).absolutePath();
        const QJsonObject english = readCatalog(folder + "/en.json");
        QStringList problems;
        for (const QFileInfo &file : QDir(folder).entryInfoList({"*.json"}, QDir::Files)) {
            const QString code = file.completeBaseName();
            const QJsonObject catalog = readCatalog(file.filePath());
            if (catalog.isEmpty())
                problems << code + ": not a JSON object, or empty";
            QSet<QString> categories{"other", Translator::pluralCategory(code, 1000000)};
            for (long long n = 0; n <= 1000; ++n)
                categories << Translator::pluralCategory(code, n);
            for (auto it = catalog.begin(); it != catalog.end(); ++it) {
                const QString where = code + ": " + it.key() + ": ";
                const QJsonValue source = english.value(it.key());
                if (source.isUndefined()) {
                    problems << where + "not in en.json";
                } else if (source.isString()) {
                    if (!it.value().isString() || it.value().toString().isEmpty())
                        problems << where + "needs a translation";
                    else if (placeholders(it.value().toString()) != placeholders(it.key()))
                        problems << where + "has other placeholders than the English";
                } else {
                    const QJsonObject forms = it.value().toObject();
                    const QStringList wanted = placeholders(source.toObject().value("other").toString());
                    for (const QString &category : categories)
                        if (forms.value(category).toString().isEmpty())
                            problems << where + "needs its " + category + " form";
                    for (auto form = forms.begin(); form != forms.end(); ++form) {
                        const QStringList has = placeholders(form.value().toString());
                        QStringList needed = wanted;
                        if (form.key() != "other")
                            needed.removeIf([&](const QString &p) { return p.endsWith('n') && !has.contains(p); });
                        if (has != needed)
                            problems << where + form.key() + " has other placeholders than the English";
                    }
                }
            }
        }
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void windowLoadsAndAnswersTheKeyboard() {
        QTemporaryDir dir;
        const QString bsb = writeSampleBsb(dir.path());
        Translator translator(dir.path() + "/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(bsb, dir.path() + "/progress.json");

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));

        auto *ref = item(window->contentItem(), "verseReference");
        QVERIFY(ref);
        QCOMPARE(ref->property("text").toString(), QString("Genesis 1:1"));

        auto *fingerHint = item(window->contentItem(), "fingerHint");
        QVERIFY(fingerHint);
        QCOMPARE(fingerHint->property("text").toString(), QString("Right middle"));

        // Type a typo, verify Backspace guidance, backspace it, then finish the verse.
        QTest::keyClick(window, 'I');
        QTest::keyClick(window, 'x');
        QCOMPARE(backend.cursorIndex(), 2);
        QVERIFY(backend.hasError());
        QCOMPARE(fingerHint->property("text").toString(), QString("Right pinky"));
        QTest::keyClick(window, Qt::Key_Backspace);
        QVERIFY(!backend.hasError());
        QCOMPARE(backend.cursorIndex(), 1);

        for (const QChar ch : QStringLiteral("n the light."))
            QTest::keyClick(window, ch.toLatin1());
        QVERIFY(backend.completed());
        QCOMPARE(backend.versesCompleted(), 1);

        auto *nextBtn = item(window->contentItem(), "nextVerseButton");
        QVERIFY(nextBtn);
        QCOMPARE(nextBtn->property("contentItem").value<QQuickItem *>()->property("color").value<QColor>(),
                 theme.accentForeground());

        // Press Enter to move to the next verse.
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(backend.verseReference(), QString("Genesis 1:3"));

        // F1 opens and Escape closes the shortcuts overlay.
        auto *help = window->findChild<QObject *>("help");
        QVERIFY(help);
        QTest::keyClick(window, Qt::Key_F1);
        QTRY_VERIFY(help->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!help->property("visible").toBool());

        // Ctrl+B opens and Escape closes the passage picker.
        auto *bookDialog = window->findChild<QObject *>("bookDialog");
        QVERIFY(bookDialog);
        QTest::keyClick(window, Qt::Key_B, Qt::ControlModifier);
        QTRY_VERIFY(bookDialog->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!bookDialog->property("visible").toBool());

        // Ctrl+U opens the passwordless user switcher; confirming delete on an
        // active user row uses a high-contrast background pill (never red-on-red).
        QVERIFY(backend.addUser("Emma", 10));
        auto *userDialog = window->findChild<QObject *>("userDialog");
        QVERIFY(userDialog);
        QTest::keyClick(window, Qt::Key_U, Qt::ControlModifier);
        QTRY_VERIFY(userDialog->property("opened").toBool());
        userDialog->setProperty("deleteConfirmIndex", 1);
        auto *removeBtn = item(window->contentItem(), "removeUserButton_1");
        if (!removeBtn)
            removeBtn = userDialog->findChild<QQuickItem *>("removeUserButton_1");
        QVERIFY(removeBtn);
        QCOMPARE(removeBtn->property("text").toString(), QString("Remove?"));
        QCOMPARE(removeBtn->property("background").value<QQuickItem *>()->property("color").value<QColor>(),
                 theme.background());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!userDialog->property("visible").toBool());

        // Ctrl+G switches to the progress dashboard and Escape returns to typing.
        QTest::keyClick(window, Qt::Key_G, Qt::ControlModifier);
        QCOMPARE(window->property("viewMode").toInt(), 1);
        QTest::keyClick(window, Qt::Key_Escape);
        QCOMPARE(window->property("viewMode").toInt(), 0);

        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }
};

QTEST_MAIN(IotaTests)
#include "iota_tests.moc"
