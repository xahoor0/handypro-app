import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class ProviderCard extends StatelessWidget {
  final ServiceProvider provider;
  final VoidCallback? onTap;
  final bool showDistance;
  final double? userLat;
  final double? userLng;

  const ProviderCard({
    super.key,
    required this.provider,
    this.onTap,
    this.showDistance = false,
    this.userLat,
    this.userLng,
  });

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    final isFav = appProvider.isFavorite(provider.id);
    double? distance;
    if (showDistance && userLat != null && userLng != null) {
      distance = provider.distanceTo(userLat!, userLng!);
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          children: [
            // Color accent top bar
            Container(
              height: 3,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  provider.avatarColor,
                  provider.avatarColor.withValues(alpha: 0.4),
                ]),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar with online ring
                  Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: provider.isOnline ? AppColors.online : AppColors.divider,
                            width: 2.5,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: provider.avatarColor,
                          child: Text(
                            provider.initials,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            color: provider.isOnline ? AppColors.online : AppColors.offline,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  // Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              provider.name,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (provider.isVerified)
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.verified_rounded, color: AppColors.primary, size: 11),
                                SizedBox(width: 3),
                                Text('Pro', style: TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.w700)),
                              ]),
                            ),
                        ]),
                        const SizedBox(height: 3),
                        Text(
                          provider.categoryName,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 7),
                        // Stars + rating
                        Row(children: [
                          _StarRating(rating: provider.rating),
                          const SizedBox(width: 5),
                          Text(
                            provider.rating.toStringAsFixed(1),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.textPrimary),
                          ),
                          Text(
                            ' (${provider.reviewCount})',
                            style: const TextStyle(fontSize: 11, color: AppColors.textLight),
                          ),
                        ]),
                      ],
                    ),
                  ),

                  // Favorite button
                  GestureDetector(
                    onTap: () => appProvider.toggleFavorite(provider),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isFav ? AppColors.error.withValues(alpha: 0.1) : AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: isFav ? AppColors.error : AppColors.textLight,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Divider + bottom row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                // Location
                const Icon(Icons.location_on_outlined, size: 13, color: AppColors.textLight),
                const SizedBox(width: 2),
                Text(provider.city, style: const TextStyle(fontSize: 11, color: AppColors.textLight)),
                if (distance != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${distance.toStringAsFixed(1)} km',
                      style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],

                const Spacer(),

                // Price + Book button
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(
                    provider.formattedRate,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary),
                  ),
                  const Text('per hour', style: TextStyle(fontSize: 9, color: AppColors.textLight)),
                ]),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
                    ],
                  ),
                  child: const Text('Book', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarRating extends StatelessWidget {
  final double rating;
  const _StarRating({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        if (i < rating.floor()) {
          return const Icon(Icons.star_rounded, color: AppColors.star, size: 14);
        } else if (i < rating) {
          return const Icon(Icons.star_half_rounded, color: AppColors.star, size: 14);
        }
        return const Icon(Icons.star_border_rounded, color: AppColors.star, size: 14);
      }),
    );
  }
}
