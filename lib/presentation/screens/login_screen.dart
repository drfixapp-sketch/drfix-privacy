import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/widgets/language_selector_sheet.dart';
import '../providers/auth_provider.dart';
import 'home_screen.dart';
import 'otp_verification_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final bool isSignUp;

  const LoginScreen({
    super.key,
    this.isSignUp = false,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isPolicyAccepted = false;
  bool _userInitiatedAction = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.isSignUp;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showErrorDialog({
    required BuildContext context,
    required String title,
    required String message,
    required String lang,
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    final isRtl = isRtlCode(lang);
    final font = AppTr.fontFamilyFor(lang);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext ctx) {
        return Directionality(
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          backgroundColor: Colors.white,
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFEF4444),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                    fontFamily: font,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: TextStyle(
              fontSize: 14,
              color: const Color(0xFF475569),
              height: 1.5,
              fontFamily: font,
            ),
          ),
          actions: [
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onAction();
                },
                style: TextButton.styleFrom(
                  backgroundColor: _brandBlue.withValues(alpha: 0.10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: Text(
                  actionLabel,
                  style: TextStyle(
                    color: _brandBlue,
                    fontWeight: FontWeight.bold,
                    fontFamily: font,
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: TextButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: Text(
                AppTr.t(lang, ar: 'حسناً', en: 'OK', ur: 'ٹھیک ہے', hi: 'ठीक है'),
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.bold,
                  fontFamily: font,
                ),
              ),
            ),
          ],
        ),
        );
      },
    );
  }

  void _showPrivacyPolicy(BuildContext context, String lang) {
    final isRtl = isRtlCode(lang);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppTr.t(lang, ar: 'سياسة الخصوصية وحماية البيانات', en: 'Privacy Policy & Terms', ur: 'رازداری کی پالیسی اور شرائط', hi: 'गोपनीयता नीति और शर्तें'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppTr.t(lang, ar: 'الامتثال القانوني والمعايير المهنية:', en: 'Legal Compliance & Standards:', ur: 'قانونی تعمیل اور معیارات:', hi: 'कानूनी अनुपालन और मानक:'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                AppTr.t(
                  lang,
                  ar: '1. تشريعات السلامة المهنية (OSHA):\nنلتزم بأعلى معايير وإرشادات السلامة العامة في توثيق وتحليل الأعطال الهندسية.\n\n'
                      '2. قوانين حماية البيانات والخصوصية:\nنلتزم بالأنظمة واللوائح المعتمدة في المملكة الأردنية الهاشمية ودول الخليج العربي (المملكة العربية السعودية، الإمارات العربية المتحدة، وغيرها) فيما يخص حفظ سرية البيانات الهندسية والشخصية وعدم مشاركتها مع أطراف ثالثة دون إذن صريح.\n\n'
                      '3. إخلاء المسؤولية الهندسية:\nالتحليلات والتوصيات المقدمة عبر التطبيق استرشادية مبنية على الذكاء الاصطناعي ويجب مراجعتها من قبل مهندس مختص ومعتمد في موقع العمل قبل اتخاذ أي قرار تنفيذي أو تصحيحي نهائي.',
                  en: '1. Occupational Safety (OSHA):\nWe adhere to general safety guidelines in identifying structural and engineering hazards.\n\n'
                      '2. Data Privacy Laws:\nWe comply with data protection regulations applicable in Jordan and GCC countries regarding data confidentiality.\n\n'
                      '3. Engineering Disclaimer:\nAnalyses provided are AI-assisted recommendations and must be verified by a licensed engineer on site.',
                  ur: '1. پیشہ ورانہ حفاظت (OSHA):\nہم انجینئرنگ خرابیوں کی تشخیص میں حفاظتی معیارات کی پابندی کرتے ہیں۔\n\n'
                      '2. ڈیٹا پرائیویسی قوانین:\nہم اردن اور خلیجی ممالک کے ڈیٹا تحفظ کے قوانین کی تعمیل کرتے ہیں۔\n\n'
                      '3. انجینئرنگ دستبرداری:\nایپ کی سفارشات AI پر مبنی رہنمائی ہیں جن کی فیلڈ میں مستند انجینئر سے تصدیق ضروری ہے۔',
                  hi: '1. व्यावसायिक सुरक्षा (OSHA):\nहम इंजीनियरिंग दोषों की पहचान में सुरक्षा दिशानिर्देशों का पालन करते हैं।\n\n'
                      '2. डेटा गोपनीयता कानून:\nहम जॉर्डन और खाड़ी देशों में लागू डेटा सुरक्षा नियमों का पालन करते हैं।\n\n'
                      '3. इंजीनियरिंग अस्वीकरण:\nप्रदान किए गए विश्लेषण AI-सहायता प्राप्त सुझाव हैं और साइट पर लाइसेंस प्राप्त इंजीनियर द्वारा सत्यापित किए जाने चाहिए।',
                ),
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppTr.t(lang, ar: 'إغلاق', en: 'Close', ur: 'بند کریں', hi: 'बंद करें')),
          ),
        ],
        ),
      ),
    );
  }

  void _toggleAuthMode() {
    setState(() {
      _isSignUp = !_isSignUp;
      _formKey.currentState?.reset();
      _confirmPasswordController.clear();
      _isPolicyAccepted = false;
    });
    _animController.reset();
    _animController.forward();
  }

  Future<void> _submit() async {
    final lang = ref.read(localeProvider).languageCode;

    if (_isSignUp && !_isPolicyAccepted) {
      _showErrorDialog(
        context: context,
        title: AppTr.t(lang, ar: 'موافقة إلزامية', en: 'Agreement Required', ur: 'لازمی منظوری', hi: 'सहमति आवश्यक'),
        message: AppTr.t(
          lang,
          ar: 'يجب الموافقة على سياسة الخصوصية وحماية البيانات وإقرار السلامة المهنية (OSHA) لإنشاء حساب جديد.',
          en: 'You must agree to the Privacy Policy and OSHA guidelines to create a new account.',
          ur: 'نیا اکاؤنٹ بنانے کے لیے آپ کو رازداری کی پالیسی اور OSHA اصولوں سے اتفاق کرنا ہوگا۔',
          hi: 'नया खाता बनाने के लिए आपको गोपनीयता नीति और OSHA दिशानिर्देशों से सहमत होना होगा।',
        ),
        lang: lang,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    _userInitiatedAction = true;
    final authNotifier = ref.read(authProvider.notifier);
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (_isSignUp) {
      final name = _nameController.text.trim();
      await authNotifier.signUpWithEmailAndPassword(
        email,
        password,
        name,
        langCode: lang,
      );
    } else {
      await authNotifier.signInWithEmailAndPassword(
        email,
        password,
        langCode: lang,
      );
    }
  }

  Future<void> _showForgotPasswordDialog(String lang) async {
    final isRtl = isRtlCode(lang);
    final font = AppTr.fontFamilyFor(lang);
    final resetCtrl = TextEditingController(text: _emailController.text.trim());
    final formKey = GlobalKey<FormState>();
    bool isSending = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _brandBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.lock_reset_rounded, color: _brandBlue, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppTr.t(lang, ar: 'إعادة تعيين كلمة المرور', en: 'Reset Password', ur: 'پاس ورڈ ری سیٹ کریں', hi: 'पासवर्ड रीसेट करें'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                      fontFamily: font,
                    ),
                  ),
                ),
              ],
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppTr.t(
                      lang,
                      ar: 'أدخل بريدك الإلكتروني المسجل وسنرسل لك رابطاً لإعادة تعيين كلمة المرور.',
                      en: 'Enter your registered email address and we will send you a password reset link.',
                      ur: 'اپنا رجسٹرڈ ای میل درج کریں، ہم آپ کو پاس ورڈ ری سیٹ لنک بھیجیں گے۔',
                      hi: 'अपना पंजीकृत ईमेल पता दर्ज करें और हम आपको पासवर्ड रीसेट लिंक भेजेंगे।',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: const Color(0xFF475569),
                      height: 1.5,
                      fontFamily: font,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: resetCtrl,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: AppTr.t(lang, ar: 'البريد الإلكتروني', en: 'Email Address', ur: 'ای میل ایڈریس', hi: 'ईमेल पता'),
                      hintText: 'name@example.com',
                      prefixIcon: const Icon(Icons.email_outlined, color: _brandBlue),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (val) {
                      final v = val?.trim() ?? '';
                      if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                        return AppTr.t(
                          lang,
                          ar: 'يرجى إدخال بريد إلكتروني صالح',
                          en: 'Please enter a valid email address',
                          ur: 'براہ کرم درست ای میل درج کریں',
                          hi: 'कृपया एक मान्य ईमेल पता दर्ज करें',
                        );
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSending ? null : () => Navigator.of(ctx).pop(),
                child: Text(
                  AppTr.t(lang, ar: 'إلغاء', en: 'Cancel', ur: 'منسوخ', hi: 'रद्द करें'),
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: isSending
                    ? null
                    : () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        setDialogState(() => isSending = true);
                        final err = await ref
                            .read(authProvider.notifier)
                            .sendPasswordResetEmail(resetCtrl.text, langCode: lang);
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (!mounted) return;
                        if (err == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF059669),
                              content: Text(
                                AppTr.t(
                                  lang,
                                  ar: 'تم إرسال رابط إعادة تعيين كلمة المرور إلى بريدك الإلكتروني.',
                                  en: 'Password reset link sent to your email.',
                                  ur: 'پاس ورڈ ری سیٹ لنک آپ کے ای میل پر بھیج دیا گیا ہے۔',
                                  hi: 'पासवर्ड रीसेट लिंक आपके ईमेल पर भेज दिया गया है।',
                                ),
                              ),
                            ),
                          );
                        } else {
                          _showErrorDialog(
                            context: context,
                            title: AppTr.t(lang, ar: 'تنبيه', en: 'Notice', ur: 'انتباہ', hi: 'सूचना'),
                            message: err,
                            lang: lang,
                          );
                        }
                      },
                child: isSending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        AppTr.t(lang, ar: 'إرسال الرابط', en: 'Send Link', ur: 'لنک بھیجیں', hi: 'लिंक भेजें'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    resetCtrl.dispose();
  }

  Future<void> _signInWithApple() async {
    final lang = ref.read(localeProvider).languageCode;
    if (_isSignUp && !_isPolicyAccepted) {
      _showErrorDialog(
        context: context,
        title: AppTr.t(lang, ar: 'موافقة إلزامية', en: 'Agreement Required', ur: 'لازمی منظوری', hi: 'सहमति आवश्यक'),
        message: AppTr.t(
          lang,
          ar: 'يجب الموافقة على سياسة الخصوصية وشروط الاستخدام أولاً.',
          en: 'You must agree to the Privacy Policy and Terms first.',
          ur: 'پہلے رازداری کی پالیسی اور شرائط سے اتفاق کریں۔',
          hi: 'पहले गोपनीयता नीति और शर्तों से सहमत हों।',
        ),
        lang: lang,
      );
      return;
    }
    _userInitiatedAction = true;
    await ref.read(authProvider.notifier).signInWithApple(langCode: lang);
  }

  Future<void> _signInWithGoogle() async {
    final lang = ref.read(localeProvider).languageCode;
    if (_isSignUp && !_isPolicyAccepted) {
      _showErrorDialog(
        context: context,
        title: AppTr.t(lang, ar: 'موافقة إلزامية', en: 'Agreement Required', ur: 'لازمی منظوری', hi: 'सहमति आवश्यक'),
        message: AppTr.t(
          lang,
          ar: 'يجب الموافقة على سياسة الخصوصية وشروط الاستخدام أولاً.',
          en: 'You must agree to the Privacy Policy and Terms first.',
          ur: 'پہلے رازداری کی پالیسی اور شرائط سے اتفاق کریں۔',
          hi: 'पहले गोपनीयता नीति और शर्तों से सहमत हों।',
        ),
        lang: lang,
      );
      return;
    }
    _userInitiatedAction = true;
    await ref.read(authProvider.notifier).signInWithGoogle(langCode: lang);
  }

  Future<void> _continueAsGuest() async {
    _userInitiatedAction = true;
    await ref.read(authProvider.notifier).signInAsGuest();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;
    final isRtl = isRtlLocale(locale);
    final font = AppTr.fontFamilyFor(lang);
    final currentLangOpt = AppTr.optionFor(lang);
    final isLoading = authState.status == AuthStatus.loading;

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (!_userInitiatedAction) return;

      if (next.status == AuthStatus.authenticated) {
        _userInitiatedAction = false;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      } else if (next.status == AuthStatus.unverified) {
        _userInitiatedAction = false;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      } else if (next.errorMessage != null && next.errorMessage != previous?.errorMessage) {
        _userInitiatedAction = false;
        final String errorMsg = next.errorMessage!;
        final isEmailInUse = errorMsg.contains('مسجل بالفعل') ||
            errorMsg.toLowerCase().contains('already in use') ||
            errorMsg.contains('email-already-in-use') ||
            errorMsg.contains('پہلے سے کسی دوسرے اکاؤنٹ');

        _showErrorDialog(
          context: context,
          title: AppTr.t(lang, ar: 'تنبيه', en: 'Notice', ur: 'انتباہ', hi: 'सूचना'),
          message: errorMsg,
          lang: lang,
          actionLabel: isEmailInUse
              ? AppTr.t(lang, ar: 'تسجيل الدخول الآن', en: 'Sign In Now', ur: 'ابھی لاگ ان کریں', hi: 'अभी साइन इन करें')
              : null,
          onAction: isEmailInUse
              ? () {
                  if (_isSignUp) {
                    _toggleAuthMode();
                  }
                }
              : null,
        );
      }
    });

    final bool canProceed = !_isSignUp || _isPolicyAccepted;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          color: const Color(0xFFF8FAFC),
          child: Stack(
            children: [
              Positioned(
                top: 40,
                left: isRtl ? null : 16,
                right: isRtl ? 16 : null,
                child: SafeArea(
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: _brandBlue),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => const HomeScreen()),
                        );
                      }
                    },
                    tooltip: AppTr.t(lang, ar: 'رجوع', en: 'Back', ur: 'واپس', hi: 'वापस'),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                left: isRtl ? 16 : null,
                right: isRtl ? null : 16,
                child: SafeArea(
                  child: TextButton.icon(
                    onPressed: () => showLanguageSelectorSheet(context, ref),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _brandBlue,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    icon: const Icon(Icons.translate_rounded, size: 16),
                    label: Text(
                      currentLangOpt.shortCode,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: AnimatedBuilder(
                          animation: _slideAnimation,
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(0, _slideAnimation.value),
                              child: child,
                            );
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [_brandBlue, _brandBlueLight],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _brandBlue.withValues(alpha: 0.25),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.engineering_rounded,
                                    size: 32,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _isSignUp
                                    ? AppTr.t(lang, ar: 'إنشاء حساب فني جديد', en: 'Create Technician Account', ur: 'نیا ٹیکنیشن اکاؤنٹ بنائیں', hi: 'नया तकनीशियन खाता बनाएं')
                                    : AppTr.t(lang, ar: 'بوابة تسجيل الدخول', en: 'Sign In Portal', ur: 'سائن ان پورٹل', hi: 'साइन इन पोर्टल'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: _brandBlue,
                                  fontFamily: font,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.03),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(18.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFE2E8F0)),
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: ElevatedButton(
                                              onPressed: _isSignUp ? _toggleAuthMode : null,
                                              style: ElevatedButton.styleFrom(
                                                elevation: 0,
                                                backgroundColor: _isSignUp
                                                    ? Colors.transparent
                                                    : _brandBlue,
                                                foregroundColor: _isSignUp
                                                    ? const Color(0xFF64748B)
                                                    : Colors.white,
                                                disabledBackgroundColor: _brandBlue,
                                                disabledForegroundColor: Colors.white,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                padding: const EdgeInsets.symmetric(vertical: 12),
                                              ),
                                              child: Text(
                                                AppTr.t(lang, ar: 'تسجيل الدخول', en: 'Sign In', ur: 'سائن ان', hi: 'साइन इन'),
                                                style: TextStyle(
                                                  fontWeight: !_isSignUp
                                                      ? FontWeight.bold
                                                      : FontWeight.w600,
                                                  fontSize: 13.5,
                                                  fontFamily: font,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: ElevatedButton(
                                              onPressed: !_isSignUp ? _toggleAuthMode : null,
                                              style: ElevatedButton.styleFrom(
                                                elevation: 0,
                                                backgroundColor: !_isSignUp
                                                    ? Colors.transparent
                                                    : _brandBlue,
                                                foregroundColor: !_isSignUp
                                                    ? const Color(0xFF64748B)
                                                    : Colors.white,
                                                disabledBackgroundColor: _brandBlue,
                                                disabledForegroundColor: Colors.white,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                padding: const EdgeInsets.symmetric(vertical: 12),
                                              ),
                                              child: Text(
                                                AppTr.t(lang, ar: 'إنشاء حساب', en: 'Sign Up', ur: 'اکاؤنٹ بنائیں', hi: 'साइन अप'),
                                                style: TextStyle(
                                                  fontWeight: _isSignUp
                                                      ? FontWeight.bold
                                                      : FontWeight.w600,
                                                  fontSize: 13.5,
                                                  fontFamily: font,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                      const SizedBox(height: 20),
                                      if (isLoading) ...[
                                        const Center(
                                          child: Padding(
                                            padding: EdgeInsets.all(32.0),
                                            child: CircularProgressIndicator(),
                                          ),
                                        ),
                                      ] else ...[
                                        Form(
                                          key: _formKey,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              if (_isSignUp) ...[
                                                  TextFormField(
                                                    controller: _nameController,
                                                     decoration: InputDecoration(
                                                      labelText: AppTr.t(lang, ar: 'الاسم بالكامل', en: 'Full Name', ur: 'پورا نام', hi: 'पूरा नाम'),
                                                      hintText: AppTr.t(lang, ar: 'مثال: أحمد', en: 'e.g. Ahmed', ur: 'مثال: احمد', hi: 'उदा. अहमद'),
                                                      prefixIcon: const Icon(Icons.person_outline),
                                                      border: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                    ),
                                                    validator: (value) {
                                                      if (_isSignUp && (value == null || value.trim().isEmpty)) {
                                                        return AppTr.t(lang, ar: 'يرجى إدخال الاسم بالكامل', en: 'Please enter your name', ur: 'براہ کرم اپنا نام درج کریں', hi: 'कृपया अपना नाम दर्ज करें');
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                  const SizedBox(height: 16),
                                                ],
                                                TextFormField(
                                                  controller: _emailController,
                                                  textDirection: TextDirection.ltr,
                                                  keyboardType: TextInputType.emailAddress,
                                                  decoration: InputDecoration(
                                                    labelText: AppTr.t(lang, ar: 'البريد الإلكتروني', en: 'Email Address', ur: 'ای میل ایڈریس', hi: 'ईमेल पता'),
                                                    hintText: 'example@domain.com',
                                                    prefixIcon: const Icon(Icons.email_outlined),
                                                    border: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                  ),
                                                  validator: (value) {
                                                    if (value == null || value.trim().isEmpty) {
                                                      return AppTr.t(
                                                        lang,
                                                        ar: 'يرجى إدخال البريد الإلكتروني',
                                                        en: 'Please enter your email',
                                                        ur: 'براہ کرم اپنا ای میل درج کریں',
                                                        hi: 'कृपया अपना ईमेल दर्ज करें',
                                                      );
                                                    }
                                                    if (!value.contains('@') || !value.contains('.')) {
                                                      return AppTr.t(
                                                        lang,
                                                        ar: 'يرجى إدخال بريد إلكتروني صالح',
                                                        en: 'Please enter a valid email',
                                                        ur: 'براہ کرم درست ای میل درج کریں',
                                                        hi: 'कृपया एक मान्य ईमेल दर्ज करें',
                                                      );
                                                    }
                                                    return null;
                                                  },
                                                ),
                                                const SizedBox(height: 16),
                                                TextFormField(
                                                  controller: _passwordController,
                                                  textDirection: TextDirection.ltr,
                                                  obscureText: _obscurePassword,
                                                  decoration: InputDecoration(
                                                    labelText: AppTr.t(lang, ar: 'كلمة المرور', en: 'Password', ur: 'پاس ورڈ', hi: 'पासवर्ड'),
                                                    prefixIcon: const Icon(Icons.lock_outline),
                                                    border: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    suffixIcon: IconButton(
                                                      icon: Icon(
                                                        _obscurePassword
                                                            ? Icons.visibility_off_outlined
                                                            : Icons.visibility_outlined,
                                                      ),
                                                      onPressed: () {
                                                        setState(() {
                                                          _obscurePassword = !_obscurePassword;
                                                        });
                                                      },
                                                    ),
                                                  ),
                                                  validator: (value) {
                                                    if (value == null || value.isEmpty) {
                                                      return AppTr.t(
                                                        lang,
                                                        ar: 'يرجى إدخال كلمة المرور',
                                                        en: 'Please enter password',
                                                        ur: 'براہ کرم پاس ورڈ درج کریں',
                                                        hi: 'कृपया पासवर्ड दर्ज करें',
                                                      );
                                                    }
                                                    if (value.length < 6) {
                                                      return AppTr.t(
                                                        lang,
                                                        ar: 'كلمة المرور يجب أن لا تقل عن 6 خانات',
                                                        en: 'Password must be at least 6 characters',
                                                        ur: 'پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے',
                                                        hi: 'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए',
                                                      );
                                                    }
                                                    return null;
                                                  },
                                                ),
                                                if (!_isSignUp) ...[
                                                  const SizedBox(height: 6),
                                                  Align(
                                                    alignment: AlignmentDirectional.centerEnd,
                                                    child: TextButton(
                                                      onPressed: () => _showForgotPasswordDialog(lang),
                                                      style: TextButton.styleFrom(
                                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                        minimumSize: Size.zero,
                                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                      ),
                                                      child: Text(
                                                        AppTr.t(lang, ar: 'نسيت كلمة المرور؟', en: 'Forgot Password?', ur: 'پاس ورڈ بھول گئے؟', hi: 'पासवर्ड भूल गए?'),
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: _brandBlue,
                                                          fontFamily: font,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                if (_isSignUp) ...[
                                                  const SizedBox(height: 16),
                                                  TextFormField(
                                                    controller: _confirmPasswordController,
                                                    textDirection: TextDirection.ltr,
                                                    obscureText: _obscureConfirmPassword,
                                                    decoration: InputDecoration(
                                                      labelText: AppTr.t(lang, ar: 'تأكيد كلمة المرور', en: 'Confirm Password', ur: 'پاس ورڈ کی تصدیق کریں', hi: 'पासवर्ड की पुष्टि करें'),
                                                      prefixIcon: const Icon(Icons.lock_clock_outlined),
                                                      border: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                      suffixIcon: IconButton(
                                                        icon: Icon(
                                                          _obscureConfirmPassword
                                                              ? Icons.visibility_off_outlined
                                                              : Icons.visibility_outlined,
                                                        ),
                                                        onPressed: () {
                                                          setState(() {
                                                            _obscureConfirmPassword = !_obscureConfirmPassword;
                                                          });
                                                        },
                                                      ),
                                                    ),
                                                    validator: (value) {
                                                      if (_isSignUp) {
                                                        if (value == null || value.isEmpty) {
                                                          return AppTr.t(
                                                            lang,
                                                            ar: 'يرجى تأكيد كلمة المرور',
                                                            en: 'Please confirm password',
                                                            ur: 'براہ کرم پاس ورڈ کی تصدیق کریں',
                                                            hi: 'कृपया पासवर्ड की पुष्टि करें',
                                                          );
                                                        }
                                                        if (value.trim() != _passwordController.text.trim()) {
                                                          return AppTr.t(
                                                            lang,
                                                            ar: 'كلمتا المرور غير متطابقتين',
                                                            en: 'Passwords do not match',
                                                            ur: 'پاس ورڈ مماثل نہیں ہیں',
                                                            hi: 'पासवर्ड मेल नहीं खाते',
                                                          );
                                                        }
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                ],
                                                if (_isSignUp) ...[
                                                  const SizedBox(height: 12),
                                                  Material(
                                                    color: Colors.transparent,
                                                    child: CheckboxListTile(
                                                      value: _isPolicyAccepted,
                                                      onChanged: (val) {
                                                        setState(() {
                                                          _isPolicyAccepted = val ?? false;
                                                        });
                                                      },
                                                      controlAffinity: ListTileControlAffinity.leading,
                                                      contentPadding: EdgeInsets.zero,
                                                      dense: true,
                                                      title: GestureDetector(
                                                        onTap: () => _showPrivacyPolicy(context, lang),
                                                        child: Text(
                                                          AppTr.t(
                                                            lang,
                                                            ar: 'أوافق على سياسة الخصوصية وحماية البيانات المعمول بها في الأردن ودول الخليج العربي، وأقر بمسؤوليتي المهنية عن تطبيق خطوات السلامة (OSHA).',
                                                            en: 'I agree to the Privacy Policy applicable in Jordan & GCC, and adhere to OSHA safety standards.',
                                                            ur: 'میں رازداری کی پالیسی اور OSHA حفاظتی معیارات پر عمل کرنے سے اتفاق کرتا ہوں۔',
                                                            hi: 'मैं गोपनीयता नीति से सहमत हूँ और OSHA सुरक्षा मानकों का पालन करने के लिए प्रतिबद्ध हूँ।',
                                                          ),
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: Color(0xFF334155),
                                                            height: 1.4,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              const SizedBox(height: 20),
                                              Container(
                                                decoration: BoxDecoration(
                                                  gradient: canProceed
                                                      ? const LinearGradient(
                                                          colors: [_brandBlue, _brandBlueLight],
                                                          begin: Alignment.centerLeft,
                                                          end: Alignment.centerRight,
                                                        )
                                                      : null,
                                                  color: canProceed ? null : Colors.grey.shade300,
                                                  borderRadius: BorderRadius.circular(12),
                                                  boxShadow: canProceed
                                                      ? [
                                                          BoxShadow(
                                                            color: _brandBlue.withValues(alpha: 0.22),
                                                            blurRadius: 8,
                                                            offset: const Offset(0, 3),
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: ElevatedButton(
                                                  onPressed: canProceed ? _submit : null,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.transparent,
                                                    shadowColor: Colors.transparent,
                                                    foregroundColor: Colors.white,
                                                    disabledBackgroundColor: Colors.transparent,
                                                    disabledForegroundColor: Colors.grey.shade500,
                                                    padding: const EdgeInsets.symmetric(vertical: 15),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    elevation: 0,
                                                  ),
                                                  child: Text(
                                                    _isSignUp
                                                        ? AppTr.t(lang, ar: 'تأكيد التسجيل وإنشاء الحساب', en: 'Confirm Registration & Sign Up', ur: 'رجسٹریشن کی تصدیق اور اکاؤنٹ بنائیں', hi: 'पंजीकरण की पुष्टि करें और साइन अप करें')
                                                        : AppTr.t(lang, ar: 'تسجيل الدخول', en: 'Sign In', ur: 'سائن ان', hi: 'साइन इन'),
                                                    style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.bold,
                                                      fontFamily: font,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              ElevatedButton(
                                                onPressed: canProceed ? _signInWithGoogle : null,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.white,
                                                  foregroundColor: const Color(0xFF1E293B),
                                                  disabledBackgroundColor: Colors.grey.shade100,
                                                  disabledForegroundColor: Colors.grey.shade400,
                                                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  elevation: 0,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    // Official Google "G" colored logo
                                                    RichText(
                                                      text: const TextSpan(
                                                        style: TextStyle(
                                                          fontSize: 22,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                        children: [
                                                          TextSpan(text: 'G', style: TextStyle(color: Color(0xFF4285F4))),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Flexible(
                                                      child: Text(
                                                        AppTr.t(lang, ar: 'تسجيل الدخول عن طريق حساب Google', en: 'Sign in with Google Account', ur: 'گوگل اکاؤنٹ سے سائن ان کریں', hi: 'Google खाते से साइन इन करें'),
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w600,
                                                          fontFamily: font,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              if (Theme.of(context).platform == TargetPlatform.iOS) ...[
                                                const SizedBox(height: 10),
                                                ElevatedButton(
                                                  onPressed: canProceed ? _signInWithApple : null,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.black,
                                                    foregroundColor: Colors.white,
                                                    disabledBackgroundColor: Colors.grey.shade800,
                                                    disabledForegroundColor: Colors.grey.shade400,
                                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    elevation: 0,
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const Icon(Icons.apple, size: 22, color: Colors.white),
                                                      const SizedBox(width: 10),
                                                      Flexible(
                                                        child: Text(
                                                          AppTr.t(lang, ar: 'تسجيل الدخول باستخدام Apple', en: 'Sign in with Apple', ur: 'Apple سے سائن ان کریں', hi: 'Apple से साइन इन करें'),
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.w600,
                                                            fontFamily: font,
                                                          ),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 10),
                                              OutlinedButton.icon(
                                                onPressed: _continueAsGuest,
                                                style: OutlinedButton.styleFrom(
                                                  backgroundColor: const Color(0xFFF8FAFC),
                                                  foregroundColor: _brandBlue,
                                                  side: BorderSide(
                                                    color: _brandBlue.withValues(alpha: 0.45),
                                                  ),
                                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                ),
                                                icon: Icon(
                                                  isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                                                  size: 18,
                                                ),
                                                label: Text(
                                                  AppTr.t(lang, ar: 'ابدأ الآن كضيف', en: 'Start as Guest', ur: 'مہمان کے طور پر شروع کریں', hi: 'अतिथि के रूप में शुरू करें'),
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    fontFamily: font,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                              TextButton(
                                                onPressed: _toggleAuthMode,
                                                child: Text(
                                                  _isSignUp
                                                      ? AppTr.t(lang, ar: 'لديك حساب بالفعل؟ سجل دخولك', en: 'Already have an account? Sign In', ur: 'پہلے سے اکاؤنٹ ہے؟ سائن ان کریں', hi: 'पहले से खाता है? साइन इन करें')
                                                      : AppTr.t(lang, ar: 'ليس لديك حساب؟ اشترك الآن', en: "Don't have an account? Sign Up", ur: 'اکاؤنٹ نہیں ہے؟ ابھی بنائیں', hi: 'खाता नहीं है? अभी साइन अप करें'),
                                                  style: TextStyle(
                                                    color: _brandBlue,
                                                    fontWeight: FontWeight.w600,
                                                    fontFamily: font,
                                                  ),
                                                ),
                                              ),
                                            ],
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
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
