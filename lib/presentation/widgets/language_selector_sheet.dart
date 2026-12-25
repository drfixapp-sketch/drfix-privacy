import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';

Future<void> showLanguageSelectorSheet(BuildContext context, WidgetRef ref) async {
  const Color brandBlue = Color(0xFF0F75BC);
  const Color brandBlueLight = Color(0xFF1988D8);

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFFF8FAFC),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Consumer(
      builder: (sheetCtx, sheetRef, _) {
        final sheetLocale = sheetRef.watch(localeProvider);
        final sheetCode = sheetLocale.languageCode;
        final sheetRtl = isRtlLocale(sheetLocale);

        return Directionality(
          textDirection: sheetRtl ? TextDirection.rtl : TextDirection.ltr,
          child: SafeArea(
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFCBD5E1),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [brandBlue, brandBlueLight],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.translate_rounded, color: Colors.white, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppTr.t(
                                  sheetCode,
                                  ar: 'اختر لغة التطبيق',
                                  en: 'Select App Language',
                                  ur: 'ایپ کی زبان منتخب کریں',
                                  hi: 'ऐप की भाषा चुनें',
                                ),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...appSupportedLanguages.map((lang) {
                        final selected = lang.code == sheetCode;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: selected ? brandBlue : const Color(0xFFE2E8F0),
                                width: selected ? 1.6 : 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              leading: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? brandBlue.withValues(alpha: 0.12)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  lang.shortCode,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? brandBlue : const Color(0xFF475569),
                                  ),
                                ),
                              ),
                              title: Text(
                                lang.nativeName,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: selected ? brandBlue : const Color(0xFF1E293B),
                                  fontFamily: AppTr.fontFamilyFor(lang.code),
                                ),
                              ),
                              subtitle: Text(
                                '${lang.englishName} • ${lang.isRtl ? 'RTL' : 'LTR'}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                              trailing: selected
                                  ? const Icon(Icons.check_circle_rounded, color: brandBlue)
                                  : const Icon(Icons.radio_button_unchecked_rounded, color: Color(0xFFCBD5E1)),
                              onTap: () {
                                sheetRef.read(localeProvider.notifier).state = Locale(lang.code);
                                Navigator.pop(ctx);
                              },
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
