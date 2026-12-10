#include <QCoreApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QThread>
#include <QVariantMap>

#include <cstdlib>
#include <iostream>

#define CHECK(condition)                                                                          \
    do {                                                                                          \
        if (!(condition)) {                                                                       \
            std::cerr << "CHECK failed at line " << __LINE__ << ": " #condition "\n";           \
            return EXIT_FAILURE;                                                                  \
        }                                                                                         \
    } while (false)

static bool waitForReady(QObject* loader) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < 3000) {
        QCoreApplication::processEvents();
        if (loader->property("status").toInt() == 1) {
            return true; // QQuickLoader::Ready
        }
        QThread::msleep(5);
    }
    return loader->property("status").toInt() == 1;
}

static QQuickItem* findVisualItem(QQuickItem* parent, const QString& objectName) {
    for (QQuickItem* child : parent->childItems()) {
        if (child->objectName() == objectName) {
            return child;
        }
        if (QQuickItem* descendant = findVisualItem(child, objectName)) {
            return descendant;
        }
    }
    return nullptr;
}

static QQuickItem* waitForVisualItem(QQuickItem* parent, const QString& objectName) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < 3000) {
        QCoreApplication::processEvents();
        if (QQuickItem* child = findVisualItem(parent, objectName)) {
            return child;
        }
        QThread::msleep(5);
    }
    return findVisualItem(parent, objectName);
}

int main(int argc, char** argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);
    QQuickWindow testWindow;
    testWindow.setGeometry(0, 0, 1024, 768);
    QQmlEngine engine;

    engine.rootContext()->setContextProperty(
        QStringLiteral("shellController"),
        QVariantMap{{QStringLiteral("clockWeekdayText"), QStringLiteral("Monday")},
                    {QStringLiteral("clockDateText"), QStringLiteral("June 10")},
                    {QStringLiteral("clockTime24Text"), QStringLiteral("9:41")}});
    engine.rootContext()->setContextProperty(
        QStringLiteral("batteryMonitor"),
        QVariantMap{{QStringLiteral("available"), true},
                    {QStringLiteral("percentage"), 100}});

    QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qml/desktop/BottomControlBar.qml")));
    if (component.status() != QQmlComponent::Ready) {
        std::cerr << component.errorString().toStdString() << "\n";
        return EXIT_FAILURE;
    }

    QObject* bar = component.create();
    CHECK(bar != nullptr);
    CHECK(bar->objectName() == QStringLiteral("unifiedBottomBar"));
    CHECK(bar->property("height").toInt() == 49);
    QQuickItem* barItem = qobject_cast<QQuickItem*>(bar);
    CHECK(barItem != nullptr);
    barItem->setParentItem(testWindow.contentItem());
    testWindow.show();
    QCoreApplication::processEvents();
    CHECK(barItem->window() == &testWindow);

    QObject* launcherLoader = bar->findChild<QObject*>(QStringLiteral("launcherModule"));
    QObject* applicationsLoader =
        bar->findChild<QObject*>(QStringLiteral("runningApplicationsModule"));
    QObject* statusLoader = bar->findChild<QObject*>(QStringLiteral("statusModule"));
    CHECK(launcherLoader != nullptr);
    CHECK(applicationsLoader != nullptr);
    CHECK(statusLoader != nullptr);
    CHECK(waitForReady(launcherLoader));
    CHECK(waitForReady(applicationsLoader));
    CHECK(waitForReady(statusLoader));

    QObject* status = statusLoader->property("item").value<QObject*>();
    CHECK(status != nullptr);
    CHECK(status->objectName() == QStringLiteral("controlBarRoot"));
    CHECK(status->property("clockLabel").toString() == QStringLiteral("Mon Jun 10 9:41"));

    QObject* battery = status->findChild<QObject*>(QStringLiteral("controlBarBatteryPercentage"));
    QObject* batteryRing = status->findChild<QObject*>(QStringLiteral("controlBarBatteryIndicator"));
    QObject* controls = status->findChild<QObject*>(QStringLiteral("controlBarControlsIcon"));
    QObject* notifications =
        status->findChild<QObject*>(QStringLiteral("controlBarNotificationsIcon"));
    CHECK(battery != nullptr);
    CHECK(battery->property("text").toString() == QStringLiteral("100%"));
    CHECK(batteryRing != nullptr);
    CHECK(controls != nullptr);
    CHECK(controls->property("name").toString() == QStringLiteral("controls"));
    CHECK(controls->property("weight").toString() == QStringLiteral("regular"));
    CHECK(notifications != nullptr);
    CHECK(notifications->property("name").toString() == QStringLiteral("notifications"));

    bar->setProperty("hasUnreadNotifications", true);
    CHECK(notifications->property("weight").toString() == QStringLiteral("fill"));
    bar->setProperty("controlsActive", true);
    CHECK(controls->property("weight").toString() == QStringLiteral("fill"));

    QVariantList windows{QVariantMap{{QStringLiteral("windowId"), 7},
                                    {QStringLiteral("title"), QStringLiteral("Files")},
                                    {QStringLiteral("active"), true},
                                    {QStringLiteral("minimized"), false}}};
    bar->setProperty("runningWindows", windows);
    QObject* applicationsSection = applicationsLoader->property("item").value<QObject*>();
    CHECK(applicationsSection != nullptr);
    CHECK(applicationsSection->property("runningWindows").toList().size() == 1);
    QQuickItem* applicationsSectionItem = qobject_cast<QQuickItem*>(applicationsSection);
    CHECK(applicationsSectionItem != nullptr);
    QQuickItem* applicationDelegate =
        waitForVisualItem(applicationsSectionItem, QStringLiteral("runningApplicationItem"));
    CHECK(applicationDelegate != nullptr);
    CHECK(applicationDelegate->property("focused").toBool());
    QQuickItem* applicationIcon =
        findVisualItem(applicationDelegate, QStringLiteral("runningApplicationIcon"));
    QQuickItem* fallbackIcon =
        findVisualItem(applicationDelegate, QStringLiteral("applicationFallbackIcon"));
    CHECK(applicationIcon != nullptr);
    CHECK(fallbackIcon != nullptr);
    CHECK(applicationIcon->property("visible").toBool() == false);
    CHECK(fallbackIcon->property("visible").toBool() == true);
    const QString applicationFallbackPath =
        QStringLiteral("qrc:/assets/phosphor/regular/dark/question-mark.svg");
    CHECK(fallbackIcon->property("sourceUrl").toUrl().toString() == applicationFallbackPath);
    CHECK(QFile::exists(QStringLiteral(":/assets/phosphor/regular/dark/question-mark.svg")));
    QQuickItem* fallbackGlyph =
        findVisualItem(fallbackIcon, QStringLiteral("phosphorGlyphImage"));
    CHECK(fallbackGlyph != nullptr);
    CHECK(waitForReady(fallbackGlyph));

    QQmlComponent probeComponent(&engine, QUrl(QStringLiteral("qrc:/qml/tests/DesignSystemProbe.qml")));
    if (probeComponent.status() != QQmlComponent::Ready) {
        std::cerr << probeComponent.errorString().toStdString() << "\n";
        delete bar;
        return EXIT_FAILURE;
    }
    QObject* probe = probeComponent.create();
    CHECK(probe != nullptr);
    CHECK(probe->property("currentMode").toString() == QStringLiteral("dark"));
    CHECK(probe->property("unknownIcon").toUrl().toString().contains(
        QStringLiteral("regular/dark/question-mark.svg")));
    CHECK(QMetaObject::invokeMethod(
        probe, "setMode", Q_ARG(QVariant, QVariant(QStringLiteral("light")))));
    CHECK(probe->property("currentMode").toString() == QStringLiteral("light"));
    CHECK(probe->property("unknownIcon").toUrl().toString().contains(
        QStringLiteral("regular/light/question-mark.svg")));
    CHECK(QMetaObject::invokeMethod(
        probe, "setMode", Q_ARG(QVariant, QVariant(QStringLiteral("invalid")))));
    CHECK(probe->property("currentMode").toString() == QStringLiteral("dark"));

    QQmlEngine missingServicesEngine;
    QQmlComponent missingServicesComponent(
        &missingServicesEngine, QUrl(QStringLiteral("qrc:/qml/desktop/BottomControlBar.qml")));
    if (missingServicesComponent.status() != QQmlComponent::Ready) {
        std::cerr << missingServicesComponent.errorString().toStdString() << "\n";
        delete probe;
        delete bar;
        return EXIT_FAILURE;
    }
    QObject* missingServicesBar = missingServicesComponent.create();
    CHECK(missingServicesBar != nullptr);
    QObject* missingServicesStatusLoader =
        missingServicesBar->findChild<QObject*>(QStringLiteral("statusModule"));
    CHECK(missingServicesStatusLoader != nullptr);
    CHECK(waitForReady(missingServicesStatusLoader));
    QObject* missingServicesStatus =
        missingServicesStatusLoader->property("item").value<QObject*>();
    CHECK(missingServicesStatus != nullptr);
    QObject* unavailableBattery =
        missingServicesStatus->findChild<QObject*>(QStringLiteral("controlBarBatteryPercentage"));
    CHECK(unavailableBattery != nullptr);
    CHECK(unavailableBattery->property("text").toString() == QStringLiteral("AC"));
    CHECK(missingServicesStatus->property("clockLabel").toString().isEmpty());

    delete missingServicesBar;
    delete probe;
    delete bar;
    QCoreApplication::processEvents();
    std::cout << "control_bar_test: unified bar, sections, theme, registry, and fallback checks passed\n";
    return EXIT_SUCCESS;
}
