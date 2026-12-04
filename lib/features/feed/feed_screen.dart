import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/territory.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user_account.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/feed_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/local_favorites.dart';
import '../../widgets/decor.dart';
import '../../widgets/hub_image.dart';
import '../onboarding/user_type_screen.dart';
import '../places/place_detail_screen.dart';
import 'create_post_screen.dart';
import 'post_card.dart';

/// Filtro rapido del feed.
enum FeedFilter {
  all('Tutti', Icons.public),
  friends('Amici', Icons.handshake),
  following('Seguiti', Icons.how_to_reg);

  const FeedFilter(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Home: "I preferiti dai Messinesi" e il feed sociale, con amici e
/// seguiti in cima.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  FeedFilter _filter = FeedFilter.all;

  @override
  void initState() {
    super.initState();
    final feed = context.read<FeedProvider>();
    if (feed.posts.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => feed.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedProvider>();
    final places = context.watch<CatalogProvider>().places;
    final userType = context.select<SessionProvider, UserType?>(
      (s) => s.user?.userType,
    );
    context.select<SessionProvider, int>((s) => s.user?.following.length ?? 0);
    final favorites = feed.localFavorites(places);
    final posts = switch (_filter) {
      FeedFilter.all => feed.posts,
      FeedFilter.friends =>
        feed.posts
            .where((post) => feed.relationTo(post.authorId) == Relation.friend)
            .toList(),
      FeedFilter.following => feed.posts.where((post) {
        final relation = feed.relationTo(post.authorId);
        return relation == Relation.friend || relation == Relation.following;
      }).toList(),
    };
    final notice = feed.notice;
    final showSkeleton = feed.isLoading && feed.posts.isEmpty;

    final header = <Widget>[
      if (notice != null) _Notice(notice),
      if (userType == null) const _UserTypeBanner(),
      SectionTitle(
        title: 'I preferiti dai Messinesi',
        subtitle: 'I posti del cuore di chi vive qui',
        icon: Icons.favorite,
        color: context.warm,
        // Solo i messinesi consigliano: apre la creazione del post con la
        // categoria "Preferiti dei Messinesi" già scelta.
        trailing: userType == UserType.messinese
            ? TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const CreatePostScreen(asLocalFavorite: true),
                  ),
                ),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Messinese'),
              )
            : null,
      ),
      _FavoritesCarousel(favorites: favorites, loading: places.isEmpty),
      const SizedBox(height: 10),
      SectionTitle(
        title: 'Dalla community',
        subtitle: 'Prima gli amici, poi chi segui',
        icon: Icons.dynamic_feed,
      ),
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final filter in FeedFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 6),
                child: FilterPill(
                  label: filter.label,
                  icon: filter.icon,
                  selected: _filter == filter,
                  onTap: () => setState(() => _filter = filter),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
    ];

    final Widget? empty = showSkeleton || posts.isNotEmpty
        ? null
        : switch (_filter) {
            FeedFilter.all => EmptyState(
              icon: Icons.photo_camera_outlined,
              title: 'Ancora nessun post',
              message: 'Pubblica il primo e racconta il tuo posto del cuore.',
              satellites: const [Icons.favorite, Icons.place],
              action: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const CreatePostScreen(),
                  ),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Nuovo post'),
              ),
            ),
            FeedFilter.friends => const EmptyState(
              icon: Icons.handshake_outlined,
              title: 'Nessun post dagli amici',
              message:
                  'Diventate amici quando vi seguite a vicenda: tocca il nome '
                  'di un autore e premi “Segui”.',
              satellites: [Icons.person_add_alt, Icons.favorite],
            ),
            FeedFilter.following => const EmptyState(
              icon: Icons.how_to_reg_outlined,
              title: 'Non segui ancora nessuno',
              message:
                  'Segui gli autori che ti piacciono: i loro post '
                  'compariranno qui.',
              satellites: [Icons.person_add_alt, Icons.star],
            ),
          };

    return RefreshIndicator(
      onRefresh: feed.load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        itemCount:
            header.length +
            (showSkeleton ? 3 : (empty == null ? posts.length : 1)),
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          final i = index - header.length;
          final Widget child;
          if (showSkeleton) {
            child = const PostSkeleton();
          } else if (empty != null) {
            child = empty;
          } else {
            final post = posts[i];
            child = PostCard(key: ValueKey(post.id), post: post);
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: child,
          );
        },
      ),
    );
  }
}

/// Carosello orizzontale di card grandi con il badge "Scelto dai Messinesi".
class _FavoritesCarousel extends StatelessWidget {
  const _FavoritesCarousel({required this.favorites, required this.loading});

  final List<LocalFavorite> favorites;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // Con testi grandi (ipovedenti) le card crescono in altezza.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final height = 250 + 40 * (scale - 1).clamp(0.0, 1.5);
    if (loading) {
      return SizedBox(
        height: height,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Shimmer(
                  child: SkeletonBox(width: 220, height: 250, radius: 26),
                ),
              ),
          ],
        ),
      );
    }
    if (favorites.isEmpty) {
      return const SizedBox(
        height: 220,
        child: EmptyState(
          icon: Icons.favorite_border,
          title: 'Ancora nessun preferito',
          message: 'Quando i messinesi consigliano un posto, lo trovi qui.',
        ),
      );
    }
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(right: 12, bottom: 6),
        itemCount: favorites.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) =>
            _FavoriteCard(favorite: favorites[index], rank: index + 1),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({required this.favorite, required this.rank});

  final LocalFavorite favorite;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final place = favorite.place;
    final heroTag = 'favorite-${place.id}';
    final average = favorite.averageRating;
    final stats = favorite.fromCommunity
        ? [
            if (favorite.recommendations > 0)
              '${favorite.recommendations} '
                  '${favorite.recommendations == 1 ? 'consiglio' : 'consigli'}',
            if (average != null)
              '♥ ${average.toStringAsFixed(1).replaceAll('.', ',')}',
          ].join(' · ')
        : place.localPick?.tip;
    return Semantics(
      button: true,
      label:
          '${place.name}, ${place.municipality}. Scelto dai Messinesi, '
          'numero $rank.',
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PlaceDetailScreen(place: place, heroTag: heroTag),
          ),
        ),
        child: Container(
          width: 220,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: softShadow(context),
            border: context.decorative
                ? null
                : Border.all(color: context.ink, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  child: place.imageRef == null
                      ? DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: AppColors.violetGradient,
                          ),
                          child: Icon(
                            categoryIcon(place.category),
                            size: 64,
                            color: Colors.white54,
                          ),
                        )
                      : HubImage(place.imageRef),
                ),
                const PhotoScrim(),
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Row(
                    children: [
                      Flexible(child: _ChosenBadge()),
                      const Spacer(),
                      HubPill(label: '#$rank', onPhoto: true, dense: true),
                    ],
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'Sora',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.place,
                            size: 14,
                            color: AppColors.violetLight,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              place.municipality,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.violetLight,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (stats != null && stats.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          favorite.fromCommunity ? stats : '“$stats”',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge distintivo della sezione.
class _ChosenBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (!context.decorative) {
      return const HubPill(label: 'Scelto dai Messinesi', icon: Icons.favorite);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: AppColors.violetGradient,
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite, size: 14, color: Colors.white),
          SizedBox(width: 4),
          Flexible(
            child: Text(
              'Scelto dai Messinesi',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Per i profili creati prima della scelta messinese/turista.
class _UserTypeBanner extends StatelessWidget {
  const _UserTypeBanner();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: context.decorative
          ? context.accent.withValues(alpha: 0.12)
          : Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: context.decorative
              ? context.accent.withValues(alpha: 0.4)
              : context.ink,
          width: context.decorative ? 1 : 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const UserTypeScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconBubble(Icons.waving_hand, color: context.warm, size: 42),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sei messinese o turista?',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Dillo a Hub-ME: i messinesi danno forma ai preferiti '
                      'della città.',
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: context.accent),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.decorative
          ? AppColors.lavender.withValues(alpha: 0.22)
          : Colors.black,
      borderRadius: BorderRadius.circular(14),
      border: context.decorative
          ? null
          : Border.all(color: context.ink, width: 2),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
