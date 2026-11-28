import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_detail_screen.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Halaman daftar pengalaman yang mengambil data dari endpoint DRF
/// `GET /api/v1/experiences/` menggunakan [FutureBuilder] dan [RefreshIndicator].
class ExperienceListScreen extends StatefulWidget {
  const ExperienceListScreen({super.key});

  @override
  State<ExperienceListScreen> createState() => _ExperienceListScreenState();
}

class _ExperienceListScreenState extends State<ExperienceListScreen> {
  late Future<List<Experience>> _experiencesFuture;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _experiencesFuture = _fetchExperiences();
  }

  Future<List<Experience>> _fetchExperiences() {
    final token = context.read<AuthState>().token;
    return context.read<ApiClient>().getExperiences(
      token: token,
      category: _selectedCategory,
    );
  }

  Future<void> _reload() async {
    final future = _fetchExperiences();
    setState(() {
      _experiencesFuture = future;
    });
    await future;
  }

  Future<void> _openCreateForm() async {
    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ExperienceFormPage()),
    );
    if (changed == true && mounted) {
      await _reload();
    }
  }

  Widget _buildCategoryChips(Color primaryColor) {
    final entries = <MapEntry<String?, String>>[
      const MapEntry(null, 'All'),
      ...Experience.categoryLabels.entries,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 6.0),
      child: Row(
        children: entries.map((entry) {
          final isSelected = _selectedCategory == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: isSelected,
              selectedColor: primaryColor.withValues(alpha: 0.18),
              labelStyle: TextStyle(
                color: isSelected ? primaryColor : const Color(0xFF475850),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              onSelected: (_) {
                setState(() {
                  _selectedCategory = entry.key;
                  _experiencesFuture = _fetchExperiences();
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Portfolio: Experiences',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      drawer: const LeftDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        onPressed: _openCreateForm,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Pengalaman'),
      ),
      body: Column(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: _buildCategoryChips(primaryColor),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Experience>>(
              future: _experiencesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 48.0,
                            color: Color(0xFF5D6F66),
                          ),
                          const SizedBox(height: 12.0),
                          Text(
                            'Failed to load experiences: ${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16.0),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _reload,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final experiences = snapshot.data ?? const <Experience>[];
                if (experiences.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _reload,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: const Center(
                              child: Text(
                                'No experiences found.',
                                style: TextStyle(
                                  fontSize: 16.0,
                                  color: Color(0xFF5D6F66),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _reload,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 780),
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          16.0,
                          10.0,
                          16.0,
                          88.0,
                        ),
                        itemCount: experiences.length,
                        itemBuilder: (context, index) {
                          final exp = experiences[index];
                          return Card(
                            elevation: 0,
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 14.0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.0),
                              side: const BorderSide(color: Color(0xFFE1E7E3)),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16.0),
                              leading: Container(
                                padding: const EdgeInsets.all(10.0),
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12.0),
                                ),
                                child: Icon(
                                  Icons.work_outline,
                                  color: primaryColor,
                                ),
                              ),
                              title: Text(
                                exp.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16.0,
                                  color: Color(0xFF1F2B25),
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8.0,
                                            vertical: 2.0,
                                          ),
                                          decoration: BoxDecoration(
                                            color: primaryColor.withValues(
                                              alpha: 0.10,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8.0,
                                            ),
                                          ),
                                          child: Text(
                                            exp.categoryDisplay,
                                            style: TextStyle(
                                              color: primaryColor,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                        if (exp.period.isNotEmpty) ...[
                                          const SizedBox(width: 8.0),
                                          Text(
                                            exp.period,
                                            style: const TextStyle(
                                              fontSize: 12.0,
                                              color: Color(0xFF6A7A72),
                                            ),
                                          ),
                                        ],
                                        const Spacer(),
                                        Icon(
                                          exp.isStarred
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 16.0,
                                          color: const Color(0xFFC59B43),
                                        ),
                                        const SizedBox(width: 4.0),
                                        Text(
                                          '${exp.starsCount}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF5D6F66),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6.0),
                                    Text(
                                      exp.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF5D6F66),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                final changed = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ExperienceDetailScreen(experience: exp),
                                  ),
                                );
                                if (changed == true && mounted) {
                                  await _reload();
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
