#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "filepicker.h"
#include "theme.h"
#include "translator.h"

namespace {

class FakeFilePicker : public FilePicker {
public:
    QString nextPath;
    void pickFile(const QString &, const QString &, const QString &,
                  const QStringList &, Callback onPicked) override {
        if (onPicked)
            onPicked(nextPath);
    }
    void pickDirectory(const QString &, const QString &, Callback onPicked) override {
        if (onPicked)
            onPicked(nextPath);
    }
};

} // namespace

class MigakiTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() {
        QQuickStyle::setStyle("Material");
    }

    void themeReadsLightAndDarkPalettes() {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        {
            QFile f(dir.path() + "/theme/colors.toml");
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write("background = \"#1e1e2e\"\nforeground = \"#cdd6f4\"\naccent = \"#89b4fa\"\n");
        }
        Theme theme(dir.path());
        QCOMPARE(theme.light(), false);
        QCOMPARE(theme.background(), QColor("#1e1e2e"));
        QCOMPARE(theme.accent(), QColor("#89b4fa"));
        QCOMPARE(theme.accentForeground(), QColor("#0d0d10"));

        {
            QFile f(dir.path() + "/theme/colors.toml");
            QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
            f.write("background = \"#eff1f5\"\nforeground = \"#4c4f69\"\naccent = \"#1e66f5\"\n");
        }
        const auto pal = Theme::readThemeColors(dir.path() + "/theme/colors.toml");
        QCOMPARE(pal.light, true);
        QCOMPARE(pal.colors.value("accent"), QColor("#1e66f5"));
    }

    void translatorSwitchesLanguages() {
        QTemporaryDir dir;
        const QString langFile = dir.path() + "/language";
        {
            QFile f(langFile);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write("pt-BR\n");
        }
        Translator tr(langFile);
        QCOMPARE(tr.language(), QString("pt-BR"));
        QCOMPARE(tr.translate("", "Play"), QString("Jogar"));
        QCOMPARE(tr.translate("", "Runner Tools"), QString("Ferramentas"));
        QCOMPARE(tr.translate("", "%Ln GPU(s) detected", nullptr, 1), QString("%Ln GPU detectada"));
        QCOMPARE(tr.translate("", "%Ln GPU(s) detected", nullptr, 3), QString("%Ln GPUs detectadas"));
    }

    void catalogsMatchEnJson() {
        auto load = [](const QString &res) {
            QFile f(res);
            if (!f.open(QIODevice::ReadOnly))
                return QJsonObject{};
            return QJsonDocument::fromJson(f.readAll()).object();
        };
        const QJsonObject en = load(":/i18n/en.json");
        const QJsonObject ptBr = load(":/i18n/pt-BR.json");
        QVERIFY(!en.isEmpty());
        for (auto it = en.begin(); it != en.end(); ++it) {
            QVERIFY2(ptBr.contains(it.key()), qPrintable("Missing in pt-BR.json: " + it.key()));
            if (it.value().isObject()) {
                QVERIFY(ptBr.value(it.key()).isObject());
                QVERIFY(ptBr.value(it.key()).toObject().contains("other"));
            }
        }
        for (auto it = ptBr.begin(); it != ptBr.end(); ++it) {
            QVERIFY2(en.contains(it.key()), qPrintable("Extra key in pt-BR.json: " + it.key()));
        }
    }

    void backendAddEditRemoveGames() {
        QTemporaryDir cfg;
        QTemporaryDir gameDir;
        const QString fakeExe = gameDir.path() + "/Game.exe";
        {
            QFile f(fakeExe);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write("MZ");
        }

        FakeFilePicker picker;
        Backend backend("", cfg.path(), &picker);
        QCOMPARE(backend.totalGameCount(), 0);

        backend.resetAddDraft();
        backend.setAddDraftField("name", "Test Visual Novel");
        backend.setAddDraftField("path", fakeExe);
        backend.setAddDraftField("runner", "proton");
        QVERIFY(backend.commitAddGame());
        QCOMPARE(backend.totalGameCount(), 1);
        QCOMPARE(backend.selectedGid(), QString("test-visual-novel"));

        backend.updateField("variant", "Soft_L");
        QCOMPARE(backend.selectedGame().value("variant").toString(), QString("Soft_L"));

        backend.updateUpscaleFilter("cunny-4x24");
        QCOMPARE(backend.selectedGame().value("upscale_profile").toMap().value("filter").toString(),
                 QString("cunny-4x24"));

        // Verify persisted atomically to disk.
        Backend reloaded("", cfg.path(), &picker);
        QCOMPARE(reloaded.totalGameCount(), 1);
        QCOMPARE(reloaded.selectedGame().value("variant").toString(), QString("Soft_L"));

        reloaded.removeSelectedGame();
        QCOMPARE(reloaded.totalGameCount(), 0);
    }

    void mainWindowLoadsWithoutQmlWarnings() {
        QTemporaryDir dir;
        const QString langFile = dir.path() + "/language";
        {
            QFile f(langFile);
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write("en\n");
        }
        Theme theme(dir.path());
        Translator translator(langFile);
        FakeFilePicker picker;
        Backend backend("", dir.path() + "/cfg", &picker);
        backend.loadDemoData();

        QQmlApplicationEngine engine;
        QStringList warnings;
        QObject::connect(&engine, &QQmlEngine::warnings, [&](const QList<QQmlError> &errs) {
            for (const auto &e : errs)
                warnings.append(e.toString());
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));

        QVERIFY2(!engine.rootObjects().isEmpty(), qPrintable(warnings.join("\n")));
        QVERIFY2(warnings.isEmpty(), qPrintable("QML warnings:\n" + warnings.join("\n")));

        auto *win = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        QVERIFY(win != nullptr);
        QCOMPARE(backend.totalGameCount(), 3);
    }
};

QTEST_MAIN(MigakiTests)
#include "migaki_tests.moc"
