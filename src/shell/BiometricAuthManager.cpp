#include "BiometricAuthManager.hpp"
#include "ShellController.hpp"
#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QTextStream>
#include <QVariantMap>

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <linux/videodev2.h>
#include <poll.h>
#include <pwd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

namespace os::shell {

namespace {
constexpr const char* kTemplateMagic = "OSBIO1";
constexpr double kMatchThreshold = 0.84;
constexpr double kMinMeanLuma = 10.0;
constexpr double kMinLumaStdDev = 3.0;
constexpr double kMinLiveTemporalDiff = 0.35;
constexpr double kMaxStaticFrameDiff = 28.0;
} // namespace

BiometricAuthManager::BiometricAuthManager(QObject* parent)
    : QObject(parent) {
    lockoutTimer_.setInterval(1000);
    connect(&lockoutTimer_, &QTimer::timeout, this, [this]() {
        if (lockoutRemainingSeconds() <= 0) {
            lockoutUntilEpochSec_ = 0;
            lockoutTimer_.stop();
        }
        emit protectionChanged();
    });

    captureTimer_.setInterval(140);
    connect(&captureTimer_, &QTimer::timeout, this, &BiometricAuthManager::runCaptureStep);

    refreshHardwareStatus();
}

BiometricAuthManager::~BiometricAuthManager() {
    stopCameraAndRelease();
}

void BiometricAuthManager::setActiveUser(const QString& username) {
    if (activeUsername_ == username) {
        return;
    }
    stopCameraAndRelease();
    activeUsername_ = username.trimmed();
    failedAttempts_ = 0;
    lockoutUntilEpochSec_ = 0;
    lockoutTimer_.stop();
    loadUserConfig();
    loadActivityLog();
    emit settingsChanged();
    emit protectionChanged();
}

void BiometricAuthManager::setStorageRootForTesting(const QString& rootDir) {
    storageRootOverride_ = rootDir;
    loadUserConfig();
    loadActivityLog();
    emit settingsChanged();
}

void BiometricAuthManager::setProvidersForTesting(ProbeProvider probeFn, FrameProvider frameFn) {
    probeProvider_ = std::move(probeFn);
    frameProvider_ = std::move(frameFn);
    refreshHardwareStatus();
}

QString BiometricAuthManager::state() const {
    switch (state_) {
    case AuthState::Idle:               return QStringLiteral("idle");
    case AuthState::InitializingCamera: return QStringLiteral("initializing_camera");
    case AuthState::CameraUnavailable:  return QStringLiteral("camera_unavailable");
    case AuthState::WaitingForFace:     return QStringLiteral("waiting_for_face");
    case AuthState::FaceDetected:       return QStringLiteral("face_detected");
    case AuthState::Scanning:           return QStringLiteral("scanning");
    case AuthState::VerifyingLiveness:  return QStringLiteral("verifying_liveness");
    case AuthState::Matching:           return QStringLiteral("matching");
    case AuthState::AuthSuccess:        return QStringLiteral("auth_success");
    case AuthState::AuthFailed:         return QStringLiteral("auth_failed");
    case AuthState::PasswordFallback:   return QStringLiteral("password_fallback");
    }
    return QStringLiteral("idle");
}

int BiometricAuthManager::lockoutRemainingSeconds() const {
    if (lockoutUntilEpochSec_ <= 0) {
        return 0;
    }
    const qint64 now = QDateTime::currentSecsSinceEpoch();
    return static_cast<int>(std::max<qint64>(0, lockoutUntilEpochSec_ - now));
}

void BiometricAuthManager::setState(AuthState next, const QString& message, const QString& guidance) {
    state_ = next;
    statusMessage_ = message;
    guidanceText_ = guidance;
    emit stateChanged();
}

void BiometricAuthManager::refreshHardwareStatus() {
    if (probeProvider_) {
        cameraCaps_ = probeProvider_();
        emit hardwareChanged();
        return;
    }

    CameraCapabilities caps;
    caps.permissionStatus = QStringLiteral("No camera device detected");
    caps.securityLevel = QStringLiteral("Unavailable");

    for (int idx = 0; idx < 8; ++idx) {
        const QString devPath = QStringLiteral("/dev/video%1").arg(idx);
        if (!QFileInfo::exists(devPath)) {
            continue;
        }

        if (::access(devPath.toUtf8().constData(), R_OK | W_OK) != 0) {
            caps.devicePath = devPath;
            caps.permissionStatus = (errno == EACCES || errno == EPERM)
                                        ? QStringLiteral("Permission denied (%1)").arg(devPath)
                                        : QStringLiteral("Inaccessible (%1)").arg(devPath);
            continue;
        }

        const int fd = ::open(devPath.toUtf8().constData(), O_RDWR | O_NONBLOCK);
        if (fd < 0) {
            caps.devicePath = devPath;
            caps.permissionStatus = (errno == EBUSY)
                                        ? QStringLiteral("Occupied by another process")
                                        : QStringLiteral("Open failed");
            continue;
        }

        struct v4l2_capability vcap{};
        if (::ioctl(fd, VIDIOC_QUERYCAP, &vcap) == 0 &&
            (vcap.device_caps & V4L2_CAP_VIDEO_CAPTURE ||
             vcap.capabilities & V4L2_CAP_VIDEO_CAPTURE)) {
            caps.available = true;
            caps.devicePath = devPath;
            caps.cardName = QString::fromUtf8(reinterpret_cast<const char*>(vcap.card)).trimmed();
            const QString upperCard = caps.cardName.toUpper();
            caps.supportsIrDepth = upperCard.contains(QStringLiteral("IR")) ||
                                   upperCard.contains(QStringLiteral("DEPTH")) ||
                                   upperCard.contains(QStringLiteral("REAL SENSE")) ||
                                   upperCard.contains(QStringLiteral("WINDOWS HELLO"));
            caps.permissionStatus = QStringLiteral("Accessible");
            caps.securityLevel = caps.supportsIrDepth
                                     ? QStringLiteral("Enhanced Local Biometric (IR/Depth)")
                                     : QStringLiteral("Basic Local Biometric (Standard RGB)");
            ::close(fd);
            break;
        }
        ::close(fd);
    }

    cameraCaps_ = caps;
    emit hardwareChanged();
}

void BiometricAuthManager::setFaceUnlockEnabled(bool enabled) {
    if (enabled && !enrolled_) {
        return;
    }
    if (faceUnlockEnabled_ == enabled) {
        return;
    }
    faceUnlockEnabled_ = enabled;
    saveUserConfig();
    recordActivity(enabled ? QStringLiteral("face_enabled") : QStringLiteral("face_disabled"),
                   enabled ? QStringLiteral("Face Unlock enabled") : QStringLiteral("Face Unlock disabled"));
    emit settingsChanged();
}

void BiometricAuthManager::startEnrollment() {
    if (enrolling_ || activeUsername_.isEmpty()) {
        return;
    }

    refreshHardwareStatus();
    if (!cameraCaps_.available) {
        setState(AuthState::CameraUnavailable,
                 QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter, check camera connection and permissions, and try again."),
                 cameraCaps_.permissionStatus);
        recordActivity(QStringLiteral("camera_unavailable"),
                       QStringLiteral("Enrollment blocked: camera unavailable"));
        return;
    }

    enrolling_ = true;
    enrollmentProgress_ = 0.05;
    collectedFrames_.clear();
    captureStepCount_ = 0;
    darkFrameCount_ = 0;
    setState(AuthState::InitializingCamera,
             QStringLiteral("Initializing camera..."),
             QStringLiteral("Activating local camera for enrollment."));

    QString openErr;
    CameraOpenStatus openStatus = CameraOpenStatus::Ok;
    if (!openV4l2Camera(&openErr, &openStatus)) {
        enrolling_ = false;
        enrollmentProgress_ = 0.0;
        setState(AuthState::CameraUnavailable, openErr,
                 QStringLiteral("Check your physical privacy shutter, camera connection, and permissions."));
        recordActivity(QStringLiteral("camera_unavailable"), openErr);
        return;
    }

    cameraActive_ = true;
    setState(AuthState::WaitingForFace,
             QStringLiteral("Waiting for face..."),
             QStringLiteral("Position your face centered in front of the camera."));
    captureTimer_.start();
}

void BiometricAuthManager::cancelEnrollment() {
    if (!enrolling_) {
        return;
    }
    stopCameraAndRelease();
    enrolling_ = false;
    enrollmentProgress_ = 0.0;
    setState(AuthState::Idle, QStringLiteral("Enrollment cancelled."));
    recordActivity(QStringLiteral("enrollment_cancelled"),
                   QStringLiteral("Face enrollment cancelled by user"));
}

void BiometricAuthManager::removeEnrollment() {
    stopCameraAndRelease();
    enrolling_ = false;
    enrollmentProgress_ = 0.0;
    if (!activeUsername_.isEmpty()) {
        QFile::remove(templatePathForUser(activeUsername_));
    }
    enrolled_ = false;
    faceUnlockEnabled_ = false;
    saveUserConfig();
    setState(AuthState::Idle, QStringLiteral("Biometric template removed."));
    recordActivity(QStringLiteral("enrollment_removed"),
                   QStringLiteral("Enrolled face template removed"));
    emit settingsChanged();
}

void BiometricAuthManager::startLockScreenAuth() {
    if (enrolling_ || activeUsername_.isEmpty()) {
        return;
    }
    if (!faceUnlockEnabled_ || !enrolled_) {
        setState(AuthState::PasswordFallback,
                 QStringLiteral("Use password to unlock."),
                 QString());
        return;
    }
    if (lockoutRemainingSeconds() > 0) {
        setState(AuthState::PasswordFallback,
                 QStringLiteral("Too many failed attempts. Try again in %1s or use password.")
                     .arg(lockoutRemainingSeconds()),
                 QString());
        return;
    }

    refreshHardwareStatus();
    if (!cameraCaps_.available) {
        setState(AuthState::CameraUnavailable,
                 QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter and try again."),
                 cameraCaps_.permissionStatus);
        recordActivity(QStringLiteral("camera_unavailable"),
                       QStringLiteral("Lock screen face unlock unavailable"));
        return;
    }

    collectedFrames_.clear();
    captureStepCount_ = 0;
    darkFrameCount_ = 0;
    setState(AuthState::InitializingCamera,
             QStringLiteral("Initializing camera..."),
             QString());

    QString openErr;
    CameraOpenStatus openStatus = CameraOpenStatus::Ok;
    if (!openV4l2Camera(&openErr, &openStatus)) {
        setState(AuthState::CameraUnavailable, openErr,
                 QStringLiteral("Check physical camera shutter, connection, or permissions."));
        recordActivity(QStringLiteral("camera_unavailable"), openErr);
        return;
    }

    cameraActive_ = true;
    setState(AuthState::WaitingForFace, QStringLiteral("Looking for face..."), QString());
    captureTimer_.start();
}

void BiometricAuthManager::cancelLockScreenAuth() {
    stopCameraAndRelease();
    if (state_ != AuthState::Idle) {
        setState(AuthState::Idle, QString());
    }
}

void BiometricAuthManager::switchToPasswordFallback() {
    stopCameraAndRelease();
    enrolling_ = false;
    setState(AuthState::PasswordFallback,
             QStringLiteral("Enter your password to unlock."),
             QString());
}

void BiometricAuthManager::stopCameraAndRelease() {
    captureTimer_.stop();
    if (mmapPtr_ && mmapPtr_ != MAP_FAILED) {
        ::munmap(mmapPtr_, mmapLen_);
        mmapPtr_ = nullptr;
        mmapLen_ = 0;
    }
    if (v4l2Fd_ >= 0) {
        enum v4l2_buf_type type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
        ::ioctl(v4l2Fd_, VIDIOC_STREAMOFF, &type);
        ::close(v4l2Fd_);
        v4l2Fd_ = -1;
    }
    collectedFrames_.clear();
    if (cameraActive_) {
        cameraActive_ = false;
        emit stateChanged();
    }
}

bool BiometricAuthManager::openV4l2Camera(QString* outError, CameraOpenStatus* outStatus) {
    if (frameProvider_) {
        if (outStatus) *outStatus = CameraOpenStatus::Ok;
        return true;
    }

    if (cameraCaps_.devicePath.isEmpty()) {
        if (outStatus) *outStatus = CameraOpenStatus::NotFound;
        if (outError) {
            *outError = QStringLiteral(
                "Camera is unavailable. Please turn ON your physical camera privacy shutter and try again.");
        }
        return false;
    }

    const int fd = ::open(cameraCaps_.devicePath.toUtf8().constData(), O_RDWR | O_NONBLOCK);
    if (fd < 0) {
        if (errno == EACCES || errno == EPERM) {
            if (outStatus) *outStatus = CameraOpenStatus::PermissionDenied;
            if (outError) *outError = QStringLiteral("Camera permission denied. Check device permissions and try again.");
        } else if (errno == EBUSY) {
            if (outStatus) *outStatus = CameraOpenStatus::Busy;
            if (outError) *outError = QStringLiteral("Camera is currently in use by another application.");
        } else {
            if (outStatus) *outStatus = CameraOpenStatus::Error;
            if (outError) *outError = QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter and try again.");
        }
        return false;
    }

    struct v4l2_format fmt{};
    fmt.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    fmt.fmt.pix.width = 640;
    fmt.fmt.pix.height = 480;
    fmt.fmt.pix.pixelformat = V4L2_PIX_FMT_YUYV;
    fmt.fmt.pix.field = V4L2_FIELD_ANY;
    if (::ioctl(fd, VIDIOC_S_FMT, &fmt) < 0) {
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Error;
        if (outError) *outError = QStringLiteral("Failed to configure camera stream format.");
        return false;
    }

    struct v4l2_requestbuffers req{};
    req.count = 1;
    req.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    req.memory = V4L2_MEMORY_MMAP;
    if (::ioctl(fd, VIDIOC_REQBUFS, &req) < 0 || req.count < 1) {
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Busy;
        if (outError) *outError = QStringLiteral("Camera buffer allocation failed (device may be busy).");
        return false;
    }

    struct v4l2_buffer buf{};
    buf.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    buf.memory = V4L2_MEMORY_MMAP;
    buf.index = 0;
    if (::ioctl(fd, VIDIOC_QUERYBUF, &buf) < 0) {
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Error;
        if (outError) *outError = QStringLiteral("Camera buffer query failed.");
        return false;
    }

    void* ptr = ::mmap(nullptr, buf.length, PROT_READ | PROT_WRITE, MAP_SHARED, fd, buf.m.offset);
    if (ptr == MAP_FAILED) {
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Error;
        if (outError) *outError = QStringLiteral("Failed to map camera buffer.");
        return false;
    }

    if (::ioctl(fd, VIDIOC_QBUF, &buf) < 0) {
        ::munmap(ptr, buf.length);
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Error;
        if (outError) *outError = QStringLiteral("Failed to queue camera buffer.");
        return false;
    }

    enum v4l2_buf_type type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    if (::ioctl(fd, VIDIOC_STREAMON, &type) < 0) {
        ::munmap(ptr, buf.length);
        ::close(fd);
        if (outStatus) *outStatus = CameraOpenStatus::Error;
        if (outError) *outError = QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter and try again.");
        return false;
    }

    v4l2Fd_ = fd;
    mmapPtr_ = ptr;
    mmapLen_ = buf.length;
    capWidth_ = static_cast<int>(fmt.fmt.pix.width);
    capHeight_ = static_cast<int>(fmt.fmt.pix.height);
    if (outStatus) *outStatus = CameraOpenStatus::Ok;
    return true;
}

BiometricAuthManager::FrameData BiometricAuthManager::readV4l2Frame() {
    if (frameProvider_) {
        return frameProvider_(captureStepCount_);
    }
    FrameData frame;
    if (v4l2Fd_ < 0 || !mmapPtr_) {
        return frame;
    }

    struct pollfd pfd{};
    pfd.fd = v4l2Fd_;
    pfd.events = POLLIN;
    if (::poll(&pfd, 1, 350) <= 0) {
        return frame;
    }

    struct v4l2_buffer buf{};
    buf.type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    buf.memory = V4L2_MEMORY_MMAP;
    if (::ioctl(v4l2Fd_, VIDIOC_DQBUF, &buf) < 0) {
        return frame;
    }

    const int w = capWidth_;
    const int h = capHeight_;
    const size_t expectedYuyv = static_cast<size_t>(w) * static_cast<size_t>(h) * 2;
    if (w > 0 && h > 0 && buf.bytesused >= expectedYuyv) {
        const auto* src = static_cast<const uint8_t*>(mmapPtr_);
        frame.width = w;
        frame.height = h;
        frame.luma.resize(static_cast<size_t>(w) * static_cast<size_t>(h));
        for (size_t i = 0; i < frame.luma.size(); ++i) {
            frame.luma[i] = src[i * 2]; // YUYV: Y0 U0 Y1 V0
        }
        frame.valid = true;
    }

    ::ioctl(v4l2Fd_, VIDIOC_QBUF, &buf);
    return frame;
}

void BiometricAuthManager::runCaptureStep() {
    ++captureStepCount_;
    FrameData frame = readV4l2Frame();

    if (!frame.valid) {
        ++darkFrameCount_;
        if (darkFrameCount_ >= 5) {
            stopCameraAndRelease();
            enrolling_ = false;
            enrollmentProgress_ = 0.0;
            setState(AuthState::CameraUnavailable,
                     QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter and try again."),
                     QStringLiteral("No usable frames received from camera."));
            recordActivity(QStringLiteral("camera_unavailable"),
                           QStringLiteral("Camera disconnected or failed to deliver frames"));
        }
        return;
    }

    if (!isFrameUsable(frame)) {
        ++darkFrameCount_;
        if (darkFrameCount_ >= 4) {
            stopCameraAndRelease();
            enrolling_ = false;
            enrollmentProgress_ = 0.0;
            setState(AuthState::CameraUnavailable,
                     QStringLiteral("Camera is unavailable. Please turn ON your physical camera privacy shutter and try again."),
                     QStringLiteral("Camera frames are dark or obstructed."));
            recordActivity(QStringLiteral("camera_unavailable"),
                           QStringLiteral("Camera blocked or privacy shutter closed"));
        }
        return;
    }
    darkFrameCount_ = 0;

    double faceConf = 0.0;
    QString guidance;
    if (!detectFaceRegion(frame, &faceConf, &guidance)) {
        setState(AuthState::WaitingForFace,
                 QStringLiteral("Waiting for face..."),
                 guidance);
        if (captureStepCount_ >= 35) {
            stopCameraAndRelease();
            enrolling_ = false;
            enrollmentProgress_ = 0.0;
            setState(AuthState::AuthFailed,
                     QStringLiteral("No face detected. Please try again or use password."),
                     QString());
            recordActivity(QStringLiteral("auth_failed"), QStringLiteral("Face detection timed out"));
        }
        return;
    }

    collectedFrames_.push_back(std::move(frame));
    if (enrolling_) {
        enrollmentProgress_ = std::min(0.85, 0.2 + 0.13 * static_cast<double>(collectedFrames_.size()));
        setState(collectedFrames_.size() == 1 ? AuthState::FaceDetected : AuthState::Scanning,
                 QStringLiteral("Scanning face..."),
                 QStringLiteral("Hold still while creating your local biometric template."));
        if (collectedFrames_.size() >= 5) {
            std::vector<FrameData> frames = std::move(collectedFrames_);
            stopCameraAndRelease();
            finishEnrollmentWithFrames(frames);
        }
    } else {
        setState(collectedFrames_.size() == 1 ? AuthState::FaceDetected : AuthState::Scanning,
                 QStringLiteral("Scanning face..."),
                 QString());
        if (collectedFrames_.size() >= 4) {
            std::vector<FrameData> frames = std::move(collectedFrames_);
            stopCameraAndRelease();
            finishAuthWithFrames(frames);
        }
    }
}

bool BiometricAuthManager::evaluateFramesForEnrollment(const std::vector<FrameData>& frames, QString* outError) {
    if (activeUsername_.isEmpty()) {
        if (outError) *outError = QStringLiteral("No active user account.");
        return false;
    }
    if (frames.size() < 3) {
        if (outError) *outError = QStringLiteral("Insufficient frames captured.");
        return false;
    }

    for (const auto& f : frames) {
        if (!isFrameUsable(f)) {
            const QString errMsg = QStringLiteral(
                "Camera is unavailable. Please turn ON your physical camera privacy shutter and try again.");
            if (outError) {
                *outError = errMsg;
            }
            setState(AuthState::CameraUnavailable, errMsg);
            return false;
        }
        double conf = 0.0;
        QString guide;
        if (!detectFaceRegion(f, &conf, &guide)) {
            if (outError) *outError = guide;
            setState(AuthState::AuthFailed, guide);
            return false;
        }
    }

    setState(AuthState::VerifyingLiveness, QStringLiteral("Verifying liveness..."));
    QString livenessReason;
    if (!verifyLivenessSequence(frames, &livenessReason)) {
        if (outError) *outError = livenessReason;
        setState(AuthState::AuthFailed, livenessReason);
        recordActivity(QStringLiteral("enrollment_failed"), livenessReason);
        return false;
    }

    std::vector<float> avgDesc(kDescriptorSize, 0.0f);
    for (const auto& f : frames) {
        const auto d = extractDescriptor(f);
        for (int i = 0; i < kDescriptorSize; ++i) {
            avgDesc[i] += d[i];
        }
    }
    double norm = 0.0;
    for (float& v : avgDesc) {
        v /= static_cast<float>(frames.size());
        norm += static_cast<double>(v) * v;
    }
    norm = std::sqrt(std::max(1e-9, norm));
    for (float& v : avgDesc) {
        v = static_cast<float>(v / norm);
    }

    if (!saveProtectedTemplate(activeUsername_, avgDesc)) {
        const QString errMsg = QStringLiteral("Failed to store protected biometric template.");
        if (outError) *outError = errMsg;
        setState(AuthState::AuthFailed, errMsg);
        return false;
    }

    enrolled_ = true;
    faceUnlockEnabled_ = true;
    saveUserConfig();
    enrollmentProgress_ = 1.0;
    enrolling_ = false;
    setState(AuthState::AuthSuccess, QStringLiteral("Face enrolled successfully."));
    recordActivity(QStringLiteral("face_enrolled"),
                   QStringLiteral("Face Unlock enrolled for %1").arg(activeUsername_));
    emit settingsChanged();
    return true;
}

void BiometricAuthManager::finishEnrollmentWithFrames(const std::vector<FrameData>& frames) {
    QString err;
    evaluateFramesForEnrollment(frames, &err);
    enrolling_ = false;
}

bool BiometricAuthManager::evaluateFramesForAuth(const std::vector<FrameData>& frames, QString* outError) {
    if (lockoutRemainingSeconds() > 0) {
        const QString errMsg = QStringLiteral("Locked out for %1s. Use password.").arg(lockoutRemainingSeconds());
        if (outError) {
            *outError = errMsg;
        }
        setState(AuthState::PasswordFallback, errMsg);
        return false;
    }

    std::vector<float> enrolledDesc;
    if (!loadProtectedTemplate(activeUsername_, &enrolledDesc)) {
        const QString errMsg = QStringLiteral("No valid enrolled biometric template.");
        if (outError) *outError = errMsg;
        setState(AuthState::PasswordFallback, errMsg);
        return false;
    }

    for (const auto& f : frames) {
        if (!isFrameUsable(f)) {
            const QString errMsg = QStringLiteral(
                "Camera is unavailable. Please turn ON your physical camera privacy shutter and try again.");
            if (outError) {
                *outError = errMsg;
            }
            setState(AuthState::CameraUnavailable, errMsg);
            recordActivity(QStringLiteral("camera_unavailable"), QStringLiteral("Camera blocked during unlock"));
            return false;
        }
    }

    setState(AuthState::VerifyingLiveness, QStringLiteral("Verifying liveness..."));
    QString livenessReason;
    if (!verifyLivenessSequence(frames, &livenessReason)) {
        ++failedAttempts_;
        if (failedAttempts_ >= kMaxFailedAttempts) {
            lockoutUntilEpochSec_ = QDateTime::currentSecsSinceEpoch() + kLockoutDurationSec;
            lockoutTimer_.start();
        }
        emit protectionChanged();
        if (outError) *outError = livenessReason;
        setState(AuthState::AuthFailed, livenessReason);
        recordActivity(QStringLiteral("auth_failed"), livenessReason);
        return false;
    }

    setState(AuthState::Matching, QStringLiteral("Matching face..."));
    double bestScore = 0.0;
    for (const auto& f : frames) {
        const auto d = extractDescriptor(f);
        bestScore = std::max(bestScore, cosineSimilarity(d, enrolledDesc));
    }

    if (bestScore >= kMatchThreshold) {
        if (shellController_ && !shellController_->completeBiometricUnlock()) {
            const QString err = shellController_->authError().isEmpty()
                                    ? QStringLiteral("Trusted backend rejected unlock.")
                                    : shellController_->authError();
            if (outError) *outError = err;
            setState(AuthState::AuthFailed, err);
            recordActivity(QStringLiteral("auth_failed"), err);
            return false;
        }

        failedAttempts_ = 0;
        lockoutUntilEpochSec_ = 0;
        lockoutTimer_.stop();
        emit protectionChanged();
        setState(AuthState::AuthSuccess, QStringLiteral("Face recognized."));
        recordActivity(QStringLiteral("auth_success"),
                       QStringLiteral("Unlocked via Face Unlock"));
        emit biometricUnlockSucceeded();
        return true;
    }

    ++failedAttempts_;
    if (failedAttempts_ >= kMaxFailedAttempts) {
        lockoutUntilEpochSec_ = QDateTime::currentSecsSinceEpoch() + kLockoutDurationSec;
        lockoutTimer_.start();
    }
    emit protectionChanged();

    const QString failMsg = lockoutRemainingSeconds() > 0
                                ? QStringLiteral("Face not recognized. Use password (%1s delay).").arg(lockoutRemainingSeconds())
                                : QStringLiteral("Face not recognized. Try again or use password.");
    if (outError) *outError = failMsg;
    setState(AuthState::AuthFailed, failMsg);
    recordActivity(QStringLiteral("auth_failed"), QStringLiteral("Face match failed"));
    return false;
}

void BiometricAuthManager::finishAuthWithFrames(const std::vector<FrameData>& frames) {
    QString err;
    evaluateFramesForAuth(frames, &err);
}

bool BiometricAuthManager::isFrameUsable(const FrameData& frame) {
    if (!frame.valid || frame.width < 16 || frame.height < 16 ||
        frame.luma.size() < static_cast<size_t>(frame.width * frame.height)) {
        return false;
    }

    double sum = 0.0;
    double sqSum = 0.0;
    const size_t n = frame.luma.size();
    for (uint8_t px : frame.luma) {
        sum += px;
        sqSum += static_cast<double>(px) * px;
    }
    const double mean = sum / static_cast<double>(n);
    const double var = std::max(0.0, (sqSum / static_cast<double>(n)) - mean * mean);
    const double stddev = std::sqrt(var);
    return mean >= kMinMeanLuma && stddev >= kMinLumaStdDev;
}

bool BiometricAuthManager::detectFaceRegion(const FrameData& frame, double* outConfidence, QString* outGuidance) {
    if (!isFrameUsable(frame)) {
        if (outConfidence) *outConfidence = 0.0;
        if (outGuidance) *outGuidance = QStringLiteral("Camera frame unusable.");
        return false;
    }

    const int w = frame.width;
    const int h = frame.height;
    const int x0 = w / 4;
    const int x1 = (w * 3) / 4;
    const int y0 = h / 5;
    const int y1 = (h * 4) / 5;

    double centerEdge = 0.0;
    double centerLuma = 0.0;
    int count = 0;
    for (int y = y0; y < y1; ++y) {
        for (int x = x0; x < x1 - 1; ++x) {
            const uint8_t cur = frame.luma[static_cast<size_t>(y * w + x)];
            const uint8_t nxt = frame.luma[static_cast<size_t>(y * w + x + 1)];
            centerEdge += std::abs(static_cast<int>(cur) - static_cast<int>(nxt));
            centerLuma += cur;
            ++count;
        }
    }

    const double meanEdge = count > 0 ? centerEdge / count : 0.0;
    const double meanLuma = count > 0 ? centerLuma / count : 0.0;
    const double conf = std::min(1.0, (meanEdge / 12.0) * (meanLuma >= 20.0 ? 1.0 : 0.4));
    if (outConfidence) *outConfidence = conf;

    if (meanLuma < 18.0) {
        if (outGuidance) *outGuidance = QStringLiteral("Lighting is too dark. Face a light source.");
        return false;
    }
    if (meanEdge < 3.2) {
        if (outGuidance) *outGuidance = QStringLiteral("Center your face in front of the camera.");
        return false;
    }
    if (outGuidance) *outGuidance = QStringLiteral("Face detected.");
    return true;
}

bool BiometricAuthManager::verifyLivenessSequence(const std::vector<FrameData>& frames, QString* outReason) {
    if (frames.size() < 2) {
        if (outReason) *outReason = QStringLiteral("Insufficient frames for liveness verification.");
        return false;
    }

    double totalDiff = 0.0;
    int pairs = 0;
    for (size_t i = 1; i < frames.size(); ++i) {
        if (frames[i].luma.size() != frames[i - 1].luma.size()) {
            continue;
        }
        double pairDiff = 0.0;
        const size_t n = frames[i].luma.size();
        for (size_t p = 0; p < n; ++p) {
            pairDiff += std::abs(static_cast<int>(frames[i].luma[p]) - static_cast<int>(frames[i - 1].luma[p]));
        }
        totalDiff += pairDiff / static_cast<double>(n);
        ++pairs;
    }

    const double avgDiff = pairs > 0 ? totalDiff / pairs : 0.0;
    if (avgDiff < kMinLiveTemporalDiff) {
        if (outReason) *outReason = QStringLiteral("Liveness check failed (static image detected). Use password.");
        return false;
    }
    if (avgDiff > kMaxStaticFrameDiff) {
        if (outReason) *outReason = QStringLiteral("Too much motion during scan. Hold still or use password.");
        return false;
    }
    return true;
}

std::vector<float> BiometricAuthManager::extractDescriptor(const FrameData& frame) {
    std::vector<float> desc(kDescriptorSize, 0.0f);
    const int w = frame.width;
    const int h = frame.height;
    const int roiX0 = w / 4;
    const int roiY0 = h / 5;
    const int roiW = std::max(16, w / 2);
    const int roiH = std::max(16, (h * 3) / 5);

    double mean = 0.0;
    for (int gy = 0; gy < 16; ++gy) {
        for (int gx = 0; gx < 16; ++gx) {
            const int sx = roiX0 + (gx * roiW) / 16;
            const int sy = roiY0 + (gy * roiH) / 16;
            const float val = static_cast<float>(frame.luma[static_cast<size_t>(sy * w + sx)]);
            desc[static_cast<size_t>(gy * 16 + gx)] = val;
            mean += val;
        }
    }
    mean /= static_cast<double>(kDescriptorSize);

    double norm = 0.0;
    for (float& v : desc) {
        v -= static_cast<float>(mean);
        norm += static_cast<double>(v) * v;
    }
    norm = std::sqrt(std::max(1e-9, norm));
    for (float& v : desc) {
        v = static_cast<float>(v / norm);
    }
    return desc;
}

double BiometricAuthManager::cosineSimilarity(const std::vector<float>& a, const std::vector<float>& b) {
    if (a.size() != b.size() || a.empty()) {
        return 0.0;
    }
    double dot = 0.0;
    for (size_t i = 0; i < a.size(); ++i) {
        dot += static_cast<double>(a[i]) * b[i];
    }
    return dot;
}

QString BiometricAuthManager::biometricDir() const {
    if (!storageRootOverride_.isEmpty()) {
        return storageRootOverride_;
    }
    return QDir::homePath() + QStringLiteral("/.local/share/os-biometrics");
}

QString BiometricAuthManager::templatePathForUser(const QString& username) const {
    return QDir(biometricDir()).filePath(username + QStringLiteral(".tmpl"));
}

QString BiometricAuthManager::configPathForUser(const QString& username) const {
    return QDir(biometricDir()).filePath(username + QStringLiteral(".conf"));
}

QString BiometricAuthManager::activityPathForUser(const QString& username) const {
    return QDir(biometricDir()).filePath(username + QStringLiteral(".activity.log"));
}

bool BiometricAuthManager::saveProtectedTemplate(const QString& username, const std::vector<float>& desc) const {
    if (username.isEmpty() || desc.size() != kDescriptorSize) {
        return false;
    }
    const QString dirPath = biometricDir();
    QDir().mkpath(dirPath);
    ::chmod(dirPath.toUtf8().constData(), 0700);

    QByteArray payload;
    payload.append(username.toUtf8());
    payload.append('\n');
    for (size_t i = 0; i < desc.size(); ++i) {
        if (i > 0) payload.append(',');
        payload.append(QByteArray::number(static_cast<double>(desc[i]), 'g', 7));
    }
    const QByteArray digest = QCryptographicHash::hash(payload, QCryptographicHash::Sha256).toHex();

    const QString path = templatePathForUser(username);
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        return false;
    }
    QTextStream out(&file);
    out << kTemplateMagic << "\n";
    out << digest << "\n";
    out << QString::fromUtf8(payload) << "\n";
    file.close();

    ::chmod(path.toUtf8().constData(), 0600);
    return true;
}

bool BiometricAuthManager::loadProtectedTemplate(const QString& username, std::vector<float>* outDesc) const {
    if (username.isEmpty() || !outDesc) {
        return false;
    }
    const QString path = templatePathForUser(username);
    struct stat st{};
    if (::stat(path.toUtf8().constData(), &st) != 0) {
        return false;
    }
    if ((st.st_mode & 077) != 0) {
        common::Logger::warn("BiometricAuthManager", "Rejected biometric template with unsafe permissions");
        return false;
    }

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return false;
    }
    const QString magic = QString::fromUtf8(file.readLine()).trimmed();
    const QByteArray storedDigest = file.readLine().trimmed();
    const QString fileUser = QString::fromUtf8(file.readLine()).trimmed();
    const QString vecLine = QString::fromUtf8(file.readLine()).trimmed();
    if (magic != QString::fromLatin1(kTemplateMagic) || fileUser != username) {
        return false;
    }

    const QByteArray payload = (fileUser + QStringLiteral("\n") + vecLine).toUtf8();
    const QByteArray expectedDigest = QCryptographicHash::hash(payload, QCryptographicHash::Sha256).toHex();
    if (storedDigest != expectedDigest) {
        common::Logger::warn("BiometricAuthManager", "Biometric template integrity check failed");
        return false;
    }

    const QStringList parts = vecLine.split(',');
    if (parts.size() != kDescriptorSize) {
        return false;
    }
    outDesc->resize(kDescriptorSize);
    for (int i = 0; i < kDescriptorSize; ++i) {
        bool ok = false;
        (*outDesc)[static_cast<size_t>(i)] = parts[i].toFloat(&ok);
        if (!ok) {
            return false;
        }
    }
    return true;
}

void BiometricAuthManager::loadUserConfig() {
    if (activeUsername_.isEmpty()) {
        enrolled_ = false;
        faceUnlockEnabled_ = false;
        return;
    }

    std::vector<float> dummy;
    enrolled_ = loadProtectedTemplate(activeUsername_, &dummy);

    common::Config cfg;
    const QString path = configPathForUser(activeUsername_);
    if (QFileInfo::exists(path)) {
        cfg.loadFromFile(path.toStdString());
        faceUnlockEnabled_ = enrolled_ && cfg.getBool("face_unlock_enabled", false);
    } else {
        faceUnlockEnabled_ = false;
    }
}

void BiometricAuthManager::saveUserConfig() const {
    if (activeUsername_.isEmpty()) {
        return;
    }
    const QString dirPath = biometricDir();
    QDir().mkpath(dirPath);
    ::chmod(dirPath.toUtf8().constData(), 0700);

    const QString path = configPathForUser(activeUsername_);
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        return;
    }
    QTextStream out(&file);
    out << "face_unlock_enabled=" << (faceUnlockEnabled_ ? "true" : "false") << "\n";
    file.close();
    ::chmod(path.toUtf8().constData(), 0600);
}

void BiometricAuthManager::recordActivity(const QString& eventType, const QString& detail) {
    appendActivityLog(eventType, detail);
    loadActivityLog();
    emit activityChanged();
}

void BiometricAuthManager::appendActivityLog(const QString& eventType, const QString& detail) {
    if (activeUsername_.isEmpty()) {
        return;
    }
    const QString dirPath = biometricDir();
    QDir().mkpath(dirPath);
    ::chmod(dirPath.toUtf8().constData(), 0700);

    const QString path = activityPathForUser(activeUsername_);
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text)) {
        return;
    }
    const QString ts = QLocale::c().toString(QDateTime::currentDateTime(),
                                            QStringLiteral("MMM d, h:mm AP"));
    QTextStream out(&file);
    out << ts << "|" << eventType << "|" << detail << "\n";
    file.close();
    ::chmod(path.toUtf8().constData(), 0600);
}

void BiometricAuthManager::loadActivityLog() {
    activityList_.clear();
    if (activeUsername_.isEmpty()) {
        return;
    }
    QFile file(activityPathForUser(activeUsername_));
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return;
    }

    QList<QVariantMap> entries;
    QTextStream in(&file);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        const QStringList parts = line.split('|');
        if (parts.size() >= 3) {
            QVariantMap m;
            m.insert(QStringLiteral("timestamp"), parts[0]);
            m.insert(QStringLiteral("eventType"), parts[1]);
            m.insert(QStringLiteral("detail"), parts.mid(2).join(QStringLiteral("|")));
            entries.prepend(m);
        }
    }
    while (entries.size() > 25) {
        entries.removeLast();
    }
    for (const auto& e : entries) {
        activityList_.append(e);
    }
}

} // namespace os::shell
