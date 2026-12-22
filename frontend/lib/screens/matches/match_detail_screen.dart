import 'package:flutter/material.dart';

import '../../models/api_models.dart';
import '../../widgets/public_profile_view.dart';

class MatchDetailScreen extends StatelessWidget {
  final MatchItem match;
  final String? heroTag;
  final bool previewMode;
  final VoidCallback? onEditProfile;

  const MatchDetailScreen({
    super.key,
    required this.match,
    this.heroTag,
    this.previewMode = false,
    this.onEditProfile,
  });

  @override
  Widget build(BuildContext context) {
    return PublicProfileView(
      match: match,
      heroTag: heroTag,
      previewMode: previewMode,
      onEditProfile: onEditProfile,
    );
  }
}
