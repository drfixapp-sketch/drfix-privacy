import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/main.dart';
import 'forum_models_and_providers.dart';

class ForumDetailsScreen extends ConsumerStatefulWidget {
  final ForumPost? post;
  final String? postId;
  const ForumDetailsScreen({Key? key, this.post, this.postId})
      : super(key: key);

  @override
  ConsumerState<ForumDetailsScreen> createState() => _ForumDetailsScreenState();
}

class _ForumDetailsScreenState extends ConsumerState<ForumDetailsScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  final TextEditingController _replyController = TextEditingController();
  final TextEditingController _technicalNameController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  bool _isExportingPdf = false;

  @override
  void dispose() {
    _replyController.dispose();
    _technicalNameController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _searchSparePartsInMaps(ForumPost post, bool isRtl) async {
    final query = isRtl
        ? 'قطع غيار وصيانة ${post.category} ${post.title} قريبة مني'
        : '${post.category} ${post.title} spare parts repair near me';
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRtl
                  ? 'تعذر فتح تطبيق الخرائط على هذا الجهاز.'
                  : 'Could not open local maps app.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRtl
                  ? 'تعذر فتح تطبيق الخرائط حالياً.'
                  : 'Unable to open maps app right now.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportDiscussionPdf({
    required BuildContext btnCtx,
    required ForumPost post,
    required List<ForumReply> approvedReplies,
    required bool isRtl,
  }) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await PdfExportService.exportAndShareForumPostReport(
        post: post,
        approvedReplies: approvedReplies,
        isRtl: isRtl,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              isRtl ? 'تعذر تصدير ملف PDF: $e' : 'PDF export failed: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = ref.watch(localeProvider).languageCode == 'ar';
    final allPosts = ref.watch(forumProvider);
    final currentPost = widget.post ??
        (allPosts.where((p) => p.id == widget.postId).isNotEmpty
            ? allPosts.firstWhere((p) => p.id == widget.postId)
            : null);

    if (currentPost == null) {
      return Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: Text(
              isRtl ? 'تفاصيل المنشور' : 'Post Details',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                fontFamily: 'Tajawal',
              ),
            ),
            backgroundColor: _brandBlue,
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: Text(
              isRtl
                  ? 'لم يتم العثور على المنشور المطلوب.'
                  : 'Requested post was not found.',
              style: const TextStyle(fontFamily: 'Tajawal'),
            ),
          ),
        ),
      );
    }

    final approvedReplies =
        currentPost.replies.where((reply) => reply.isApproved).toList();

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            isRtl
                ? 'تفاصيل العطل والخبرات والردود'
                : 'Fault Details & Solutions',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'Tajawal',
            ),
          ),
          centerTitle: true,
          elevation: 0,
          backgroundColor: _brandBlue,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── بطاقة سؤال العطل ──
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (currentPost.category.isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _brandBlue.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      currentPost.category,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _brandBlue,
                                        fontFamily: 'Tajawal',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                Text(
                                  currentPost.title,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E293B),
                                    fontFamily: 'Tajawal',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isRtl
                                      ? 'بواسطة: ${currentPost.author} (${currentPost.specialty})'
                                      : 'By: ${currentPost.author} (${currentPost.specialty})',
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                    fontFamily: 'Tajawal',
                                  ),
                                ),
                                const Divider(height: 22, color: Color(0xFFF1F5F9)),
                                Text(
                                  currentPost.description,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.55,
                                    color: Color(0xFF334155),
                                    fontFamily: 'Tajawal',
                                  ),
                                ),
                                if (currentPost.imageUrl != null &&
                                    currentPost.imageUrl!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12.0),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        currentPost.imageUrl!,
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                        loadingBuilder: (context, child, progress) {
                                          if (progress == null) return child;
                                          return Container(
                                            height: 180,
                                            color: Colors.grey.shade100,
                                            child: const Center(
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            ),
                                          );
                                        },
                                        errorBuilder: (_, __, ___) => Container(
                                          height: 100,
                                          color: Colors.grey.shade100,
                                          child: const Center(
                                            child: Icon(Icons.broken_image_rounded,
                                                color: Colors.grey, size: 36),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else if (currentPost.localImagePath != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12.0),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: kIsWeb
                                          ? Container(
                                              width: double.infinity,
                                              height: 140,
                                              color: const Color(0xFFF1F5F9),
                                              child: Center(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.image_rounded,
                                                        color: Color(0xFF94A3B8),
                                                        size: 36),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      isRtl
                                                          ? 'الصورة متاحة على التطبيق'
                                                          : 'Image available on mobile app',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: Color(0xFF94A3B8),
                                                        fontFamily: 'Tajawal',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                          : Image.file(
                                              File(currentPost.localImagePath!),
                                              width: double.infinity,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, __, ___) =>
                                                  const SizedBox.shrink(),
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // ── قسم الردود الفنية المعتمدة + أزرار الإجراءات الذكية ──
                          Consumer(
                            builder: (context, ref, child) {
                              final repliesAsync = ref.watch(
                                  liveApprovedRepliesStreamProvider(
                                      currentPost.id));
                              return repliesAsync.when(
                                data: (liveReplies) {
                                  final repliesToShow = liveReplies.isNotEmpty
                                      ? liveReplies
                                      : approvedReplies;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildActionButtonsRow(
                                        post: currentPost,
                                        replies: repliesToShow,
                                        isRtl: isRtl,
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        isRtl
                                            ? 'الردود الفنية المعتمدة (${repliesToShow.length})'
                                            : 'Verified Technical Solutions (${repliesToShow.length})',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: _brandBlue,
                                          fontFamily: 'Tajawal',
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      if (repliesToShow.isEmpty)
                                        Text(
                                          isRtl
                                              ? 'لا توجد ردود معتمدة بعد.'
                                              : 'No verified solutions yet.',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: Color(0xFF64748B),
                                            fontFamily: 'Tajawal',
                                          ),
                                        )
                                      else
                                        ListView.builder(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          itemCount: repliesToShow.length,
                                          itemBuilder: (context, index) {
                                            final reply = repliesToShow[index];
                                            final bool isBestSolution =
                                                index == 0;
                                            return Container(
                                              padding: const EdgeInsets.all(14),
                                              margin: const EdgeInsets.only(
                                                  bottom: 10),
                                              decoration: BoxDecoration(
                                                color: isBestSolution
                                                    ? const Color(0xFFF0FDF4)
                                                    : Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: isBestSolution
                                                      ? const Color(0xFF10B981)
                                                      : const Color(0xFFE2E8F0),
                                                  width:
                                                      isBestSolution ? 1.4 : 1,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (isBestSolution) ...[
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                            0xFFD1FAE5),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(20),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          const Icon(
                                                            Icons
                                                                .verified_rounded,
                                                            size: 13,
                                                            color: Color(
                                                                0xFF047857),
                                                          ),
                                                          const SizedBox(
                                                              width: 4),
                                                          Text(
                                                            isRtl
                                                                ? 'حل معتمد'
                                                                : 'Verified Solution',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 10.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Color(
                                                                  0xFF047857),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                  ],
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text(
                                                        reply.author,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 13,
                                                          color: _brandBlue,
                                                          fontFamily: 'Tajawal',
                                                        ),
                                                      ),
                                                      Text(
                                                        reply.specialty,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color:
                                                              Color(0xFF64748B),
                                                          fontFamily: 'Tajawal',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    reply.content,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      height: 1.45,
                                                      color: Color(0xFF1E293B),
                                                      fontFamily: 'Tajawal',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  );
                                },
                                loading: () => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isRtl
                                          ? 'الردود الفنية المعتمدة (${approvedReplies.length})'
                                          : 'Verified Solutions (${approvedReplies.length})',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: _brandBlue,
                                        fontFamily: 'Tajawal',
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(12.0),
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      ),
                                    ),
                                  ],
                                ),
                                error: (e, _) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isRtl
                                          ? 'الردود الفنية المعتمدة (${approvedReplies.length})'
                                          : 'Verified Solutions (${approvedReplies.length})',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: _brandBlue,
                                        fontFamily: 'Tajawal',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      isRtl
                                          ? 'تعذر جلب البث المباشر للردود: $e'
                                          : 'Failed to load live replies: $e',
                                      style: const TextStyle(
                                          color: Colors.red, fontSize: 11),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ── نموذج إضافة رد هندسي جديد ──
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _technicalNameController,
                                decoration: InputDecoration(
                                  hintText: isRtl
                                      ? 'اسم الفني أو التخصص'
                                      : 'Technician / Specialty',
                                  border: const OutlineInputBorder(),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 10),
                                  hintStyle: const TextStyle(
                                      fontSize: 12, fontFamily: 'Tajawal'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _experienceController,
                                decoration: InputDecoration(
                                  hintText: isRtl
                                      ? 'سنوات الخبرة / المهارة'
                                      : 'Experience / Skill',
                                  border: const OutlineInputBorder(),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 10),
                                  hintStyle: const TextStyle(
                                      fontSize: 12, fontFamily: 'Tajawal'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _replyController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            hintText: isRtl
                                ? 'اكتب الحل الهندسي المقترح أو الخبرة العملية...'
                                : 'Write your proposed engineering solution...',
                            border: const OutlineInputBorder(),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                            hintStyle: const TextStyle(
                                fontSize: 12.5, fontFamily: 'Tajawal'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _brandBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: Text(
                              isRtl
                                  ? 'إرسال الرد الهندسي'
                                  : 'Submit Engineering Solution',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Tajawal',
                              ),
                            ),
                            onPressed: () {
                              final name = _technicalNameController.text.trim();
                              final experience =
                                  _experienceController.text.trim();
                              final solution = _replyController.text.trim();

                              if (solution.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(isRtl
                                        ? 'يرجى إدخال نص الحل الهندسي أولاً'
                                        : 'Please enter the engineering solution first'),
                                  ),
                                );
                                return;
                              }

                              ref
                                  .read(forumProvider.notifier)
                                  .addPendingReply(
                                    currentPost.id,
                                    name.isEmpty
                                        ? (isRtl ? 'فني مستضيف' : 'Guest Tech')
                                        : name,
                                    experience.isEmpty
                                        ? (isRtl
                                            ? 'مهارة غير محددة'
                                            : 'General')
                                        : experience,
                                    solution,
                                  );

                              _replyController.clear();
                              _technicalNameController.clear();
                              _experienceController.clear();
                              FocusScope.of(context).unfocus();

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: _brandBlue,
                                  content: Text(isRtl
                                      ? 'تم إرسال ردك الهندسي لطابور مراجعة الإدارة بنجاح'
                                      : 'Your solution was submitted for admin review'),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtonsRow({
    required ForumPost post,
    required List<ForumReply> replies,
    required bool isRtl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Builder(
          builder: (btnCtx) => Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_brandBlue, _brandBlueLight],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isExportingPdf
                  ? null
                  : () => _exportDiscussionPdf(
                        btnCtx: btnCtx,
                        post: post,
                        approvedReplies: replies,
                        isRtl: isRtl,
                      ),
              icon: _isExportingPdf
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 19),
              label: Text(
                isRtl
                    ? 'تصدير ومشاركة المناقشة PDF'
                    : 'Export & Share Discussion PDF',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: _brandBlue,
            side: BorderSide(color: _brandBlue.withValues(alpha: 0.45)),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () => _searchSparePartsInMaps(post, isRtl),
          icon: const Icon(Icons.location_on_rounded, size: 18),
          label: Text(
            isRtl
                ? 'البحث عن قطع الغيار في الخرائط المحلية'
                : 'Search Spare Parts in Local Maps',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
