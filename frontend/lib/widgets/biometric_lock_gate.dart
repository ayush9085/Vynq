import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/device_security_service.dart';
import '../theme.dart';
import 'vynk_components.dart';

/// Covers the app when Biometric Lock is enabled and prompts native unlock.
class BiometricLockGate extends StatefulWidget {
  final Widget child;
  const BiometricLockGate({super.key, required this.child});

  @override
  State<BiometricLockGate> createState() => _BiometricLockGateState();
}

class _BiometricLockGateState extends State<BiometricLockGate>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeviceSecurityService.instance.biometricLockEnabled.addListener(
      _onPrefChanged,
    );
    if (DeviceSecurityService.instance.biometricLockEnabled.value) {
      _locked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _promptUnlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DeviceSecurityService.instance.biometricLockEnabled.removeListener(
      _onPrefChanged,
    );
    super.dispose();
  }

  void _onPrefChanged() {
    if (!DeviceSecurityService.instance.biometricLockEnabled.value && _locked) {
      setState(() => _locked = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!DeviceSecurityService.instance.biometricLockEnabled.value) return;
    if (state == AppLifecycleState.paused) {
      if (mounted && !_authenticating) {
        setState(() => _locked = true);
      }
    } else if (state == AppLifecycleState.resumed && _locked) {
      unawaited(_promptUnlock());
    }
  }

  Future<void> _promptUnlock() async {
    if (_authenticating) return;
    setState(() => _authenticating = true);
    final ok = await DeviceSecurityService.instance.authenticateBiometric(
      title: 'Unlock Vynk',
      subtitle: 'Verify fingerprint, face, or PIN to open your chats',
    );
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (ok) _locked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: Material(
              color: VynkColors.background,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const VynkLogo(height: 36),
                      const SizedBox(height: 28),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: VynkColors.surfaceLight,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: VynkColors.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 38,
                          color: VynkColors.primary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Vynk is Locked',
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Verify your fingerprint or device PIN to view profiles and chats.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: VynkColors.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      VynkButton(
                        label: _authenticating ? 'Verifying...' : 'Unlock Vynk',
                        icon: Icons.lock_open_rounded,
                        loading: _authenticating,
                        width: 210,
                        onPressed: _authenticating ? null : _promptUnlock,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
