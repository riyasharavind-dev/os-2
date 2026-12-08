#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>

#include <cstdint>
#include <functional>
#include <vector>

namespace os::shell {

class ShellController;

/**
 * @brief Local-first Face Unlock, V4L2 camera abstraction, template storage,
 *        liveness verification, failed-attempt protection, and security activity log.
 */
class BiometricAuthManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY stateChanged)
    Q_PROPERTY(QString guidanceText READ guidanceText NOTIFY stateChanged)
    Q_PROPERTY(bool faceUnlockEnabled READ faceUnlockEnabled NOTIFY settingsChanged)
    Q_PROPERTY(bool enrolled READ enrolled NOTIFY settingsChanged)
    Q_PROPERTY(bool enrolling READ enrolling NOTIFY stateChanged)
    Q_PROPERTY(double enrollmentProgress READ enrollmentProgress NOTIFY stateChanged)
    Q_PROPERTY(bool cameraActive READ cameraActive NOTIFY stateChanged)
    Q_PROPERTY(bool cameraAvailable READ cameraAvailable NOTIFY hardwareChanged)
    Q_PROPERTY(QString cameraDevicePath READ cameraDevicePath NOTIFY hardwareChanged)
    Q_PROPERTY(QString cameraName READ cameraName NOTIFY hardwareChanged)
    Q_PROPERTY(QString cameraPermissionStatus READ cameraPermissionStatus NOTIFY hardwareChanged)
    Q_PROPERTY(QString securityLevelText READ securityLevelText NOTIFY hardwareChanged)
    Q_PROPERTY(bool supportsIrDepth READ supportsIrDepth NOTIFY hardwareChanged)
    Q_PROPERTY(int failedAttempts READ failedAttempts NOTIFY protectionChanged)
    Q_PROPERTY(int maxFailedAttempts READ maxFailedAttempts CONSTANT)
    Q_PROPERTY(int lockoutRemainingSeconds READ lockoutRemainingSeconds NOTIFY protectionChanged)
    Q_PROPERTY(QVariantList securityActivity READ securityActivity NOTIFY activityChanged)

public:
    enum class AuthState {
        Idle,
        InitializingCamera,
        CameraUnavailable,
        WaitingForFace,
        FaceDetected,
        Scanning,
        VerifyingLiveness,
        Matching,
        AuthSuccess,
        AuthFailed,
        PasswordFallback
    };
    Q_ENUM(AuthState)

    struct FrameData {
        int width = 0;
        int height = 0;
        std::vector<uint8_t> luma; // Grayscale Y channel (width * height)
        bool valid = false;
    };

    enum class CameraOpenStatus {
        Ok,
        NotFound,
        PermissionDenied,
        Busy,
        Error
    };

    struct CameraCapabilities {
        bool available = false;
        bool supportsIrDepth = false;
        QString devicePath;
        QString cardName;
        QString permissionStatus;
        QString securityLevel;
    };

    explicit BiometricAuthManager(QObject* parent = nullptr);
    ~BiometricAuthManager() override;

    void setShellController(ShellController* controller) { shellController_ = controller; }
    void setActiveUser(const QString& username);
    void setStorageRootForTesting(const QString& rootDir);

    using FrameProvider = std::function<FrameData(int frameIndex)>;
    using ProbeProvider = std::function<CameraCapabilities()>;
    void setProvidersForTesting(ProbeProvider probeFn, FrameProvider frameFn);

    QString state() const;
    AuthState authState() const { return state_; }
    QString statusMessage() const { return statusMessage_; }
    QString guidanceText() const { return guidanceText_; }
    bool faceUnlockEnabled() const { return faceUnlockEnabled_; }
    bool enrolled() const { return enrolled_; }
    bool enrolling() const { return enrolling_; }
    double enrollmentProgress() const { return enrollmentProgress_; }
    bool cameraActive() const { return cameraActive_; }
    bool cameraAvailable() const { return cameraCaps_.available; }
    QString cameraDevicePath() const { return cameraCaps_.devicePath; }
    QString cameraName() const { return cameraCaps_.cardName; }
    QString cameraPermissionStatus() const { return cameraCaps_.permissionStatus; }
    QString securityLevelText() const { return cameraCaps_.securityLevel; }
    bool supportsIrDepth() const { return cameraCaps_.supportsIrDepth; }
    int failedAttempts() const { return failedAttempts_; }
    int maxFailedAttempts() const { return kMaxFailedAttempts; }
    int lockoutRemainingSeconds() const;
    QVariantList securityActivity() const { return activityList_; }

    Q_INVOKABLE void refreshHardwareStatus();
    Q_INVOKABLE void setFaceUnlockEnabled(bool enabled);
    Q_INVOKABLE void startEnrollment();
    Q_INVOKABLE void cancelEnrollment();
    Q_INVOKABLE void removeEnrollment();
    Q_INVOKABLE void startLockScreenAuth();
    Q_INVOKABLE void cancelLockScreenAuth();
    Q_INVOKABLE void switchToPasswordFallback();

    // Synchronous test/helper evaluation entry points
    bool evaluateFramesForEnrollment(const std::vector<FrameData>& frames, QString* outError = nullptr);
    bool evaluateFramesForAuth(const std::vector<FrameData>& frames, QString* outError = nullptr);
    void recordActivity(const QString& eventType, const QString& detail);

    static constexpr int kMaxFailedAttempts = 5;
    static constexpr int kLockoutDurationSec = 30;
    static constexpr int kDescriptorSize = 256; // 16x16 normalized facial descriptor

signals:
    void stateChanged();
    void settingsChanged();
    void hardwareChanged();
    void protectionChanged();
    void activityChanged();
    void biometricUnlockSucceeded();

private:
    void setState(AuthState next, const QString& message, const QString& guidance = QString());
    void stopCameraAndRelease();
    bool openV4l2Camera(QString* outError, CameraOpenStatus* outStatus);
    FrameData readV4l2Frame();
    void runCaptureStep();
    void finishEnrollmentWithFrames(const std::vector<FrameData>& frames);
    void finishAuthWithFrames(const std::vector<FrameData>& frames);

    void loadUserConfig();
    void saveUserConfig() const;
    QString biometricDir() const;
    QString templatePathForUser(const QString& username) const;
    QString configPathForUser(const QString& username) const;
    QString activityPathForUser(const QString& username) const;
    void loadActivityLog();
    void appendActivityLog(const QString& eventType, const QString& detail);

    static bool isFrameUsable(const FrameData& frame);
    static bool detectFaceRegion(const FrameData& frame, double* outConfidence, QString* outGuidance);
    static bool verifyLivenessSequence(const std::vector<FrameData>& frames, QString* outReason);
    static std::vector<float> extractDescriptor(const FrameData& frame);
    static double cosineSimilarity(const std::vector<float>& a, const std::vector<float>& b);
    bool saveProtectedTemplate(const QString& username, const std::vector<float>& desc) const;
    bool loadProtectedTemplate(const QString& username, std::vector<float>* outDesc) const;

    ShellController* shellController_ = nullptr;
    QString activeUsername_;
    QString storageRootOverride_;

    AuthState state_ = AuthState::Idle;
    QString statusMessage_;
    QString guidanceText_;

    bool faceUnlockEnabled_ = false;
    bool enrolled_ = false;
    bool enrolling_ = false;
    double enrollmentProgress_ = 0.0;
    bool cameraActive_ = false;

    CameraCapabilities cameraCaps_;
    int failedAttempts_ = 0;
    qint64 lockoutUntilEpochSec_ = 0;
    QTimer lockoutTimer_;
    QTimer captureTimer_;

    // V4L2 state
    int v4l2Fd_ = -1;
    void* mmapPtr_ = nullptr;
    size_t mmapLen_ = 0;
    int capWidth_ = 0;
    int capHeight_ = 0;
    int captureStepCount_ = 0;
    int darkFrameCount_ = 0;
    std::vector<FrameData> collectedFrames_;

    ProbeProvider probeProvider_;
    FrameProvider frameProvider_;

    QVariantList activityList_;
};

} // namespace os::shell
