# ADR-0006: Local V4L2 Biometric Processing and Supervisor PAM Account Verification

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `src/shell/BiometricAuthManager.{hpp,cpp}`, `src/auth/PamAuthenticator.{hpp,cpp}`, `src/shell/ShellController.cpp`, `src/shell/main.cpp`, `qml/desktop/Island.qml`, `qml/desktop/LockScreen.qml`, `qml/apps/SettingsWindow.qml`

## Context & Problem
Face Unlock must operate locally on Linux hardware without cloud dependencies, handle standard RGB webcams and physical privacy shutters safely, and integrate with the root supervisor's PAM lifecycle without allowing QML to bypass authentication.

## Considered Alternatives
1. External cloud or Python/OpenCV service.
2. Direct QML unlock bypass without supervisor verification.
3. Local C++ V4L2 capture + protected `0600` descriptor template + supervisor `--auth-fd` `pam_acct_mgmt` verification.

## Decision
Implement local V4L2 capture, temporal liveness checks, and SHA-256-checked `0600` descriptor templates in `BiometricAuthManager`, and require `ShellController::completeBiometricUnlock()` to verify template ownership/permissions and `PamAuthenticator::verifyAccount()` (`pam_acct_mgmt`) in the root supervisor.

## Consequences
- **Positive**: Zero external/cloud dependencies, immediate V4L2 resource release, and enforced PAM account validity.
- **Negative**: Standard RGB webcams only support basic temporal liveness (no 3D IR anti-spoofing unless IR hardware is present).
