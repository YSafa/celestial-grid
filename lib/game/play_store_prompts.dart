import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';

import 'store_prompts.dart';

/// [UpdateService] with Google Play's "flexible" in-app update: Play shows
/// its own window in the player's language, downloads while they play, and
/// installs when told to. Only works for an app installed from Play.
class PlayUpdateService implements UpdateService {
  @override
  Future<UpdateStatus> check() async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.installStatus == InstallStatus.downloaded) {
        return UpdateStatus.downloaded;
      }
      return info.updateAvailability == UpdateAvailability.updateAvailable &&
              info.flexibleUpdateAllowed
          ? UpdateStatus.available
          : UpdateStatus.none;
    } on Object catch (e) {
      debugPrint('Update check failed: $e');
      return UpdateStatus.none;
    }
  }

  @override
  Future<bool> download() async {
    try {
      return await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success;
    } on Object catch (e) {
      debugPrint('Update failed: $e');
      return false;
    }
  }

  @override
  void install() {
    // The plugin never answers this call (the app closes), so it is not
    // awaited.
    unawaited(
      InAppUpdate.completeFlexibleUpdate().catchError((Object e) {
        debugPrint('Update install failed: $e');
      }),
    );
  }
}

/// [ReviewService] with Google Play's in-app review window.
class PlayReviewService implements ReviewService {
  @override
  Future<bool> available() async {
    try {
      return await InAppReview.instance.isAvailable();
    } on Object {
      return false;
    }
  }

  @override
  Future<void> request() async {
    try {
      await InAppReview.instance.requestReview();
    } on Object catch (e) {
      debugPrint('Review request failed: $e');
    }
  }
}
