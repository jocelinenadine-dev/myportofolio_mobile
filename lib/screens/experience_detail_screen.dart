import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Halaman detail pengalaman yang menampilkan seluruh atribut [Experience],
/// beserta dukungan aksi terautentikasi: Star Toggle, Edit (PATCH), dan Hapus (DELETE).
class ExperienceDetailScreen extends StatefulWidget {
  const ExperienceDetailScreen({required this.experience, super.key});

  final Experience experience;

  @override
  State<ExperienceDetailScreen> createState() => _ExperienceDetailScreenState();
}

class _ExperienceDetailScreenState extends State<ExperienceDetailScreen> {
  late Experience _experience;
  bool _hasMutated = false;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _experience = widget.experience;
  }

  Future<void> _handleUnauthorized(AuthState authState) async {
    await authState.logout();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Sesi habis (401). Silakan login kembali.'),
        ),
      );
    await ensureLoggedIn(context);
  }

  Future<void> _toggleStar() async {
    final id = _experience.id;
    if (id == null) return;

    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final authState = context.read<AuthState>();
    final token = authState.token;
    if (token == null) return;

    setState(() => _isBusy = true);
    try {
      final result = await context.read<ApiClient>().toggleExperienceStar(
        id,
        token: token,
      );
      if (!mounted) return;
      setState(() {
        _experience = _experience.copyWith(
          isStarred: result.isStarred,
          starsCount: result.starsCount,
        );
        _hasMutated = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized(authState);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Gagal mengubah status star (HTTP ${e.statusCode}).',
              ),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _editExperience() async {
    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final updated = await Navigator.push<Experience>(
      context,
      MaterialPageRoute(
        builder: (_) => ExperienceFormPage(existingExperience: _experience),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _experience = updated;
        _hasMutated = true;
      });
    }
  }

  Future<void> _deleteExperience() async {
    final id = _experience.id;
    if (id == null) return;

    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          title: const Text('Hapus Pengalaman?'),
          content: Text(
            'Apakah kamu yakin ingin menghapus "${_experience.title}" secara permanen dari backend?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final authState = context.read<AuthState>();
    final token = authState.token;
    if (token == null) return;

    setState(() => _isBusy = true);
    try {
      await context.read<ApiClient>().deleteExperience(id, token: token);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Pengalaman berhasil dihapus.'),
          ),
        );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized(authState);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Gagal menghapus pengalaman (HTTP ${e.statusCode}).',
              ),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildDetailBlock(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Color(0xFF3E6353),
            ),
          ),
          const SizedBox(height: 4.0),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15.0,
              color: Color(0xFF1F2B25),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;
    final String thumbnailUrl = (_experience.thumbnail ?? '').trim();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.pop(context, _hasMutated);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _experience.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            IconButton(
              tooltip: 'Edit Experience (PATCH)',
              onPressed: _isBusy ? null : _editExperience,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete Experience (DELETE)',
              onPressed: _isBusy ? null : _deleteExperience,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 24.0,
                ),
                child: Container(
                  padding: const EdgeInsets.all(24.0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.0),
                    border: Border.all(color: const Color(0xFFE1E7E3)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (thumbnailUrl.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12.0),
                          child: Image.network(
                            thumbnailUrl,
                            width: double.infinity,
                            height: 220,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: double.infinity,
                                height: 120,
                                color: const Color(0xFFF6F7F4),
                                child: const Center(
                                  child: Text('Thumbnail tidak dapat dimuat.'),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 20.0),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              _experience.title,
                              style: const TextStyle(
                                fontSize: 22.0,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1F2B25),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12.0),
                          OutlinedButton.icon(
                            onPressed: _isBusy ? null : _toggleStar,
                            icon: Icon(
                              _experience.isStarred
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: const Color(0xFFC59B43),
                            ),
                            label: Text('${_experience.starsCount}'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16.0),
                      _buildDetailBlock(
                        'CATEGORY',
                        _experience.categoryDisplay,
                      ),
                      _buildDetailBlock(
                        'PERIOD & STATUS',
                        _experience.period.isNotEmpty
                            ? '${_experience.period} (${_experience.isOngoing ? 'Ongoing' : 'Completed'})'
                            : (_experience.isOngoing ? 'Ongoing' : 'Completed'),
                      ),
                      if (_experience.startedAt != null &&
                          _experience.startedAt!.isNotEmpty)
                        _buildDetailBlock('STARTED AT', _experience.startedAt!),
                      if (_experience.endedAt != null &&
                          _experience.endedAt!.isNotEmpty)
                        _buildDetailBlock('ENDED AT', _experience.endedAt!),
                      _buildDetailBlock('DESCRIPTION', _experience.description),
                      if (thumbnailUrl.isNotEmpty)
                        _buildDetailBlock('THUMBNAIL URL', thumbnailUrl),
                      const SizedBox(height: 8.0),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isBusy ? null : _editExperience,
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                          ),
                          const SizedBox(width: 12.0),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFDC2626),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _isBusy ? null : _deleteExperience,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Hapus'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
