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

#include <cstdlib>
#include <iostream>

class WifiUnavailableBackend final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool serviceAvailable READ serviceAvailable CONSTANT)
    Q_PROPERTY(bool hardwareAvailable READ hardwareAvailable CONSTANT)
    Q_PROPERTY(bool enabled READ enabled CONSTANT)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorMessageChanged)

public:
    bool serviceAvailable() const { return true; }
    bool hardwareAvailable() const { return false; }
    bool enabled() const { return false; }
    QString errorMessage() const { return {}; }
    Q_INVOKABLE void refresh() {}

signals:
    void errorMessageChanged();
};

#define CHECK(condition)                                                                          \
    do {                                                                                          \
        if (!(condition)) {                                                                       \
            std::cerr << "CHECK failed at line " << __LINE__ << ": " #condition "\n";           \
            return EXIT_FAILURE;                                                                  \
        }                                                                                         \
    } while (false)

static bool waitForStatus(QObject* loader, int expectedStatus) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < 3000) {
        QCoreApplication::processEvents();
        if (loader->property("status").toInt() == expectedStatus) return true;
        QThread::msleep(5);
    }
    return loader->property("status").toInt() == expectedStatus;
}

static QQuickItem* findVisualItem(QQuickItem* parent, const QString& objectName) {
    if (parent == nullptr) return nullptr;
    for (QQuickItem* child : parent->childItems()) {
        if (child->objectName() == objectName) return child;
        if (QQuickItem* match = findVisualItem(child, objectName)) return match;
    }
    return nullptr;
}

static QQuickItem* findVisualItemByProperty(QQuickItem* parent, const char* property,
                                            const QVariant& expectedValue) {
    if (parent == nullptr) return nullptr;
    for (QQuickItem* child : parent->childItems()) {
        if (child->property(property) == expectedValue) return child;
        if (QQuickItem* match = findVisualItemByProperty(child, property, expectedValue)) {
            return match;
        }
    }
    return nullptr;
}

int main(int argc, char** argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);
    QQmlEngine engine;
    WifiUnavailableBackend wifi;
    engine.rootContext()->setContextProperty(QStringLiteral("wifiService"), &wifi);

    QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qml/desktop/ControlCenter.qml")));
    if (component.status() != QQmlComponent::Ready) {
        std::cerr << component.errorString().toStdString() << "\n";
        return EXIT_FAILURE;
    }
    QObject* object = component.create();
    CHECK(object != nullptr);
    auto* panel = qobject_cast<QQuickItem*>(object);
    CHECK(panel != nullptr);
    CHECK(panel->width() == 279);
    CHECK(panel->height() == 454);

    QQuickWindow window;
    window.setGeometry(0, 0, 800, 600);
    panel->setParentItem(window.contentItem());
    window.show();
    panel->setProperty("open", true);

    QObject* connectivity = object->findChild<QObject*>(QStringLiteral("controlCenterConnectivityModule"));
    QObject* media = object->findChild<QObject*>(QStringLiteral("controlCenterMediaModule"));
    QObject* brightness = object->findChild<QObject*>(QStringLiteral("controlCenterBrightnessSlider"));
    QObject* volume = object->findChild<QObject*>(QStringLiteral("controlCenterVolumeSlider"));
    CHECK(connectivity != nullptr);
    CHECK(media != nullptr);
    CHECK(brightness != nullptr);
    CHECK(volume != nullptr);
    CHECK(waitForStatus(connectivity, 1)); // Loader.Ready
    CHECK(waitForStatus(media, 1));
    CHECK(waitForStatus(brightness, 1));
    CHECK(waitForStatus(volume, 1));

    QObject* connectivityItem = connectivity->property("item").value<QObject*>();
    QObject* mediaItem = media->property("item").value<QObject*>();
    CHECK(connectivityItem != nullptr);
    CHECK(mediaItem != nullptr);
    CHECK(connectivityItem->property("wifiStatusMessage").toString()
          == QStringLiteral("No Wi-Fi adapter detected. Ethernet remains available."));
    auto* connectivityVisual = qobject_cast<QQuickItem*>(connectivityItem);
    CHECK(connectivityVisual != nullptr);
    QQuickItem* wifiAction = findVisualItem(connectivityVisual, QStringLiteral("wifiAction"));
    CHECK(wifiAction != nullptr);
    CHECK(!wifiAction->property("available").toBool());
    QQuickItem* wifiIcon = findVisualItemByProperty(
            wifiAction, "name", QVariant(QStringLiteral("wifi")));
    CHECK(wifiIcon != nullptr);
    CHECK(wifiIcon->property("sourceUrl").toUrl().toString()
          == QStringLiteral("qrc:/assets/phosphor/regular/dark/wifi-high.svg"));
    CHECK(mediaItem->findChild<QObject*>(QStringLiteral("controlCenterMediaTitle")) != nullptr);

    auto* panelItem = qobject_cast<QQuickItem*>(object);
    CHECK(panelItem != nullptr);
    int slotCount = 0;
    for (QQuickItem* child : panelItem->childItems()) {
        if (child->objectName() == QStringLiteral("controlCenterFeatureSlots")) {
            for (QQuickItem* slot : child->childItems()) {
                if (slot->objectName() == QStringLiteral("controlCenterFutureSlot")) ++slotCount;
            }
        }
    }
    CHECK(slotCount == 12);
    CHECK(QFile::exists(QStringLiteral(":/assets/phosphor/regular/dark/wifi-high.svg")));
    CHECK(QFile::exists(QStringLiteral(":/assets/phosphor/regular/light/gear.svg")));

    QQmlComponent themeProbeComponent(&engine,
                                     QUrl(QStringLiteral("qrc:/qml/tests/DesignSystemProbe.qml")));
    CHECK(themeProbeComponent.status() == QQmlComponent::Ready);
    QObject* themeProbe = themeProbeComponent.create();
    CHECK(themeProbe != nullptr);
    CHECK(themeProbe->property("currentMode").toString() == QStringLiteral("dark"));
    CHECK(QMetaObject::invokeMethod(themeProbe, "setMode",
                                    Q_ARG(QVariant, QVariant(QStringLiteral("light")))));
    CHECK(themeProbe->property("currentMode").toString() == QStringLiteral("light"));
    CHECK(themeProbe->property("unknownIcon").toUrl().toString()
          .contains(QStringLiteral("regular/light/question-mark.svg")));
    CHECK(QMetaObject::invokeMethod(themeProbe, "setMode",
                                    Q_ARG(QVariant, QVariant(QStringLiteral("invalid")))));
    CHECK(themeProbe->property("currentMode").toString() == QStringLiteral("dark"));

    panel->setProperty("brightnessSliderSource", QUrl(QStringLiteral("qrc:/missing-control-center-module.qml")));
    CHECK(waitForStatus(brightness, 3)); // Loader.Error
    QCoreApplication::processEvents();
    QObject* fallback = object->findChild<QObject*>(QStringLiteral("controlCenterBrightnessFallback"));
    CHECK(fallback != nullptr);
    CHECK(fallback->property("visible").toBool());
    CHECK(connectivity->property("status").toInt() == 1);
    CHECK(media->property("status").toInt() == 1); // Independent module remains available.
    CHECK(volume->property("status").toInt() == 1);

    delete themeProbe;
    delete object;
    QCoreApplication::processEvents();
    std::cout << "control_center_ui_test: layout, modules, missing Wi-Fi hardware, resources, and fallback passed\n";
    return EXIT_SUCCESS;
}

#include "test_control_center_ui.moc"
