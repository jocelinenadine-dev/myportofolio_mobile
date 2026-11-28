import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Halaman formulir untuk menambahkan (POST) atau mengubah (PATCH) entri [Experience]
/// pada endpoint Django REST Framework `/api/v1/experiences/` dengan autentikasi token.
class ExperienceFormPage extends StatefulWidget {
  const ExperienceFormPage({this.existingExperience, super.key});

  final Experience? existingExperience;

  bool get isEditing => existingExperience != null;

  @override
  State<ExperienceFormPage> createState() => _ExperienceFormPageState();
}

class _ExperienceFormPageState extends State<ExperienceFormPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _endDateController = TextEditingController();

  late String _title;
  late String _category;
  late String _description;
  late String _thumbnail;
  late bool _isOngoing;
  DateTime? _endDate;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExperience;
    _title = existing?.title ?? '';
    _category =
        (existing != null &&
            Experience.categoryLabels.containsKey(existing.category))
        ? existing.category
        : 'organization';
    _description = existing?.description ?? '';
    _thumbnail = existing?.thumbnail ?? '';
    _isOngoing = existing?.isOngoing ?? true;
    if (existing?.endedAt != null && existing!.endedAt!.isNotEmpty) {
      final parsed = DateTime.tryParse(existing.endedAt!);
      if (parsed != null) {
        _endDate = parsed;
        _endDateController.text = _formatDate(parsed);
        _isOngoing = false;
      }
    }
  }

  @override
  void dispose() {
    _endDateController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  bool _isValidHttpUrl(String raw) {
    final Uri? uri = Uri.tryParse(raw.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _selectEndDate(BuildContext context) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? now,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
        _endDateController.text = _formatDate(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final authState = context.read<AuthState>();
    final token = authState.token;
    if (token == null) return;

    setState(() => _isSubmitting = true);

    final String? cleanedThumbnail = _thumbnail.trim().isEmpty
        ? null
        : _thumbnail.trim();
    final String? isoEndedAt = (!_isOngoing && _endDate != null)
        ? DateTime.utc(
            _endDate!.year,
            _endDate!.month,
            _endDate!.day,
          ).toIso8601String()
        : null;

    final apiClient = context.read<ApiClient>();

    try {
      final Experience saved;
      if (widget.isEditing && widget.existingExperience!.id != null) {
        saved = await apiClient.updateExperience(
          widget.existingExperience!.id!,
          <String, dynamic>{
            'title': _title.trim(),
            'description': _description.trim(),
            'category': _category,
            'thumbnail': cleanedThumbnail,
            'ended_at': isoEndedAt,
          },
          token: token,
        );
      } else {
        final newExperience = Experience(
          title: _title.trim(),
          description: _description.trim(),
          category: _category,
          thumbnail: cleanedThumbnail,
          endedAt: isoEndedAt,
        );
        saved = await apiClient.createExperience(newExperience, token: token);
      }

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      final primaryColor = Theme.of(context).colorScheme.primary;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.0),
            ),
            title: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: primaryColor),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Text(
                    widget.isEditing
                        ? 'Pengalaman berhasil diperbarui!'
                        : 'Pengalaman berhasil disimpan!',
                    style: const TextStyle(
                      fontSize: 18.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Judul / Posisi: ${saved.title}'),
                  const SizedBox(height: 6.0),
                  Text('Kategori: ${saved.categoryDisplay}'),
                  const SizedBox(height: 6.0),
                  Text(
                    'Status: ${saved.isOngoing ? 'Ongoing' : 'Completed (${_endDateController.text})'}',
                  ),
                  const SizedBox(height: 6.0),
                  Text('Deskripsi: ${saved.description}'),
                  if ((saved.thumbnail ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6.0),
                    Text('Thumbnail: ${saved.thumbnail}'),
                  ],
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('OK'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;
      if (widget.isEditing) {
        Navigator.pop(context, saved);
      } else if (Navigator.canPop(context)) {
        Navigator.pop(context, true);
      } else {
        _formKey.currentState!.reset();
        setState(() {
          _title = '';
          _category = 'organization';
          _description = '';
          _thumbnail = '';
          _isOngoing = true;
          _endDate = null;
          _endDateController.clear();
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await authState.logout();
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('Sesi habis (401). Silakan login kembali.'),
            ),
          );
        await ensureLoggedIn(context);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Gagal menyimpan pengalaman (HTTP ${e.statusCode}).',
              ),
            ),
          );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Terjadi kesalahan jaringan: $e'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Widget _buildSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0, top: 6.0),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: Color(0xFF3E6353),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit Experience Form' : 'Add Experience Form',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      drawer: widget.isEditing ? null : const LeftDrawer(),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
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
                      Text(
                        widget.isEditing
                            ? 'Perbarui Riwayat Pengalaman'
                            : 'Tambah Riwayat Pengalaman',
                        style: const TextStyle(
                          fontSize: 20.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F2B25),
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      const Text(
                        'Data akan disinkronkan dengan endpoint Django REST Framework (/api/v1/experiences/).',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF5D6F66),
                        ),
                      ),
                      const SizedBox(height: 20.0),

                      _buildSectionLabel('INFORMASI UTAMA'),

                      // === 1. Judul / Posisi Pengalaman ===
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14.0),
                        child: TextFormField(
                          initialValue: _title,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: Chairperson of MPK / Google Student Ambassador',
                            labelText: 'Judul / Posisi Pengalaman',
                            prefixIcon: Icon(Icons.work_outline),
                          ),
                          onChanged: (value) => _title = value,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Judul pengalaman tidak boleh kosong!';
                            }
                            if (value.trim().length < 3) {
                              return 'Judul pengalaman minimal 3 karakter!';
                            }
                            if (value.trim().length > 255) {
                              return 'Judul pengalaman maksimal 255 karakter!';
                            }
                            return null;
                          },
                        ),
                      ),

                      // === 2. Kategori Pengalaman (sesuai EXPERIENCE_CHOICES Django) ===
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18.0),
                        child: DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: 'Kategori Pengalaman',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          initialValue: _category,
                          items: Experience.categoryLabels.entries
                              .map(
                                (entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                              )
                              .toList(),
                          onChanged: (newValue) {
                            if (newValue != null) {
                              setState(() => _category = newValue);
                            }
                          },
                        ),
                      ),

                      _buildSectionLabel('STATUS & PERIODE'),

                      // === 3. Status Masih Berlangsung (Ongoing) ===
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14.0),
                        child: Material(
                          color: const Color(0xFFF6F7F4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.0),
                            side: const BorderSide(color: Color(0xFFE1E7E3)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: SwitchListTile(
                            activeThumbColor: primaryColor,
                            title: const Text(
                              'Masih Berlangsung (Ongoing)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14.0,
                              ),
                            ),
                            subtitle: const Text(
                              'Aktifkan jika pengalaman ini masih aktif dijalani saat ini',
                              style: TextStyle(fontSize: 12.5),
                            ),
                            value: _isOngoing,
                            onChanged: (value) {
                              setState(() {
                                _isOngoing = value;
                                if (_isOngoing) {
                                  _endDate = null;
                                  _endDateController.clear();
                                }
                              });
                            },
                          ),
                        ),
                      ),

                      // === 4. Tanggal Selesai (Jika tidak ongoing) ===
                      if (!_isOngoing)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18.0),
                          child: TextFormField(
                            controller: _endDateController,
                            readOnly: true,
                            decoration: const InputDecoration(
                              hintText: 'Pilih Tanggal Selesai (YYYY-MM-DD)',
                              labelText: 'Tanggal Selesai',
                              prefixIcon: Icon(Icons.event_available_outlined),
                              suffixIcon: Icon(Icons.arrow_drop_down),
                            ),
                            onTap: () => _selectEndDate(context),
                            validator: (value) {
                              if (_isOngoing) return null;
                              if (value == null ||
                                  value.trim().isEmpty ||
                                  _endDate == null) {
                                return 'Tanggal selesai wajib dipilih jika sudah berakhir!';
                              }
                              return null;
                            },
                          ),
                        ),

                      _buildSectionLabel('DETAIL & THUMBNAIL'),

                      // === 5. Deskripsi Pengalaman ===
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14.0),
                        child: TextFormField(
                          initialValue: _description,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Tuliskan deskripsi peran, kontribusi, atau dampak kegiatan',
                            labelText: 'Deskripsi Pengalaman',
                            alignLabelWithHint: true,
                            prefixIcon: Icon(Icons.description_outlined),
                          ),
                          onChanged: (value) => _description = value,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Deskripsi pengalaman tidak boleh kosong!';
                            }
                            if (value.trim().length < 10) {
                              return 'Deskripsi pengalaman minimal 10 karakter!';
                            }
                            return null;
                          },
                        ),
                      ),

                      // === 6. Thumbnail URL (Opsional) ===
                      Padding(
                        padding: const EdgeInsets.only(bottom: 22.0),
                        child: TextFormField(
                          initialValue: _thumbnail,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            hintText: 'https://contoh-gambar.com/thumb.png (opsional)',
                            labelText: 'URL Thumbnail Dokumentasi (Opsional)',
                            prefixIcon: Icon(Icons.image_outlined),
                          ),
                          onChanged: (value) => _thumbnail = value,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return null;
                            }
                            if (!_isValidHttpUrl(value)) {
                              return 'Format URL tidak valid! Gunakan awalan http:// atau https://';
                            }
                            return null;
                          },
                        ),
                      ),

                      // === Tombol Simpan ===
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15.0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.0),
                            ),
                          ),
                          onPressed: _isSubmitting ? null : _submit,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            widget.isEditing ? 'Perbarui' : 'Simpan',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15.0,
                            ),
                          ),
                        ),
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
