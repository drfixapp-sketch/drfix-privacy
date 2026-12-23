import 'package:flutter/material.dart';

class DesignSubTemplate {
  final String titleAr;
  final String titleEn;
  final String briefAr;
  final String briefEn;

  const DesignSubTemplate({
    required this.titleAr,
    required this.titleEn,
    required this.briefAr,
    required this.briefEn,
  });

  String title(bool isRtl) => isRtl ? titleAr : titleEn;
  String brief(bool isRtl) => isRtl ? briefAr : briefEn;
}

class DesignDisciplineConfig {
  final String id;
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final Color color;
  final List<String> referenceCodes;
  final List<DesignSubTemplate> subTemplates;

  const DesignDisciplineConfig({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.icon,
    required this.color,
    required this.referenceCodes,
    required this.subTemplates,
  });

  String name(bool isRtl) => isRtl ? nameAr : nameEn;
}

/// القائمة المركزية القابلة للتوسع للتخصصات الهندسية السبعة
const List<DesignDisciplineConfig> designDisciplines = [
  DesignDisciplineConfig(
    id: 'electrical',
    nameAr: 'الهندسة الكهربائية والقوى',
    nameEn: 'Electrical & Power',
    icon: Icons.electric_bolt_rounded,
    color: Color(0xFF0F75BC),
    referenceCodes: ['IEC 60364', 'NEC (NFPA 70)', 'IEC 61439'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'لوحة توزيع رئيسية (MDB)',
        titleEn: 'Main Distribution Board (MDB)',
        briefAr: 'تصميم لوحة توزيع رئيسية 400V / 3-Phase مع قواطع حماية وتأريض ومراقبة الجهد.',
        briefEn: 'Design a 400V 3-phase Main Distribution Board with MCCBs, earthing, and voltage metering.',
      ),
      DesignSubTemplate(
        titleAr: 'لوحة تشغيل مضخة Star-Delta',
        titleEn: 'Star-Delta Pump Control Panel',
        briefAr: 'تصميم دائرة قوى وتحكم Star-Delta لمحرك 3 فاز 22kW مع حماية ضد فقدان الفاز والحمل الزائد.',
        briefEn: 'Design a Star-Delta power & control circuit for a 22kW 3-phase motor with phase-loss & overload protection.',
      ),
      DesignSubTemplate(
        titleAr: 'تغذية كابل رئيسي ومفتاح تحويل ATS',
        titleEn: 'Main Feeder & ATS Transfer System',
        briefAr: 'حساب وتصميم كابل تغذية رئيسي مع لوحة تحويل أوتوماتيكي ATS بين الشبكة والمولد.',
        briefEn: 'Size main feeder cable and design an Automatic Transfer Switch (ATS) between grid and generator.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'automation',
    nameAr: 'التحكم والأتمتة والميكاترونكس',
    nameEn: 'Automation, PLC & Mechatronics',
    icon: Icons.memory_rounded,
    color: Color(0xFF7C3AED),
    referenceCodes: ['IEC 61131-3', 'IEC 60204-1', 'ISO 13849'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'منظومة سير ناقل بحساسات وPLC',
        titleEn: 'PLC Conveyor & Sensor System',
        briefAr: 'تصميم منظومة تحكم لسير ناقل صناعي باستخدام PLC، انفرتر VFD، وحساسات تقارب وطوارئ.',
        briefEn: 'Design a PLC + VFD industrial conveyor control system with proximity sensors and E-stop safety.',
      ),
      DesignSubTemplate(
        titleAr: 'محطة ضخ ذكية بمستشعرات مستوى',
        titleEn: 'Smart Level-Controlled Pump Station',
        briefAr: 'تصميم نظام أتمتة لتبديل مضختين بالتناوب حسب مستوى الخزان مع شاشة HMI وإنذار أعطال.',
        briefEn: 'Design an automated duty/standby dual-pump station with level sensors, HMI, and fault alarms.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'mechanical',
    nameAr: 'الهندسة الميكانيكية والموائع',
    nameEn: 'Mechanical, Pumps & Hydraulics',
    icon: Icons.settings_applications_rounded,
    color: Color(0xFF0284C7),
    referenceCodes: ['ASME B31.3', 'ISO 5199', 'API 610'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'منظومة ضخ مياه متعددة المراحل',
        titleEn: 'Multistage Water Pumping System',
        briefAr: 'تصميم شبكة ضخ مياه بمعدل تدفق 30 م3/ساعة ورفع 45 متر مع صمامات عدم رجوع ومحبس أمان.',
        briefEn: 'Design a water pumping skid for 30 m3/h at 45m head with check valves, isolation, and relief protection.',
      ),
      DesignSubTemplate(
        titleAr: 'وحدة قدرة هيدروليكية (HPU)',
        titleEn: 'Hydraulic Power Unit (HPU)',
        briefAr: 'تصميم وحدة هيدروليك لمكبس صناعي بضغط تشغيل 180 بار مع مبرد زيت وفلتر خط راجع.',
        briefEn: 'Design an HPU for an industrial press at 180 bar with oil cooler and return-line filtration.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'hvac',
    nameAr: 'التكييف والتبريد والطاقة الحرارية',
    nameEn: 'HVAC & Thermal',
    icon: Icons.ac_unit_rounded,
    color: Color(0xFF0891B2),
    referenceCodes: ['ASHRAE 90.1', 'ASHRAE 62.1', 'SMACNA'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'نظام تكييف VRF لمبنى تجاري',
        titleEn: 'Commercial VRF HVAC System',
        briefAr: 'تصميم منظومة تكييف VRF لمكاتب بمساحة 350 م2 مع توزيع هواء نقي ومخارج دكت معزولة.',
        briefEn: 'Design a VRF cooling system for a 350 m2 commercial office with fresh air ventilation and insulated ducts.',
      ),
      DesignSubTemplate(
        titleAr: 'غرفة تبريد صناعية (Cold Room)',
        titleEn: 'Industrial Cold Storage Room',
        briefAr: 'تصميم غرفة تبريد حفظ أغذية بدرجة +2°C مع حساب الحمل الحراري واختيار الضاغط والمبخر.',
        briefEn: 'Design a +2C cold storage room including heat load estimation, compressor, and evaporator sizing.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'solar',
    nameAr: 'الطاقة والطاقة المتجددة',
    nameEn: 'Energy & Solar PV',
    icon: Icons.solar_power_rounded,
    color: Color(0xFFD97706),
    referenceCodes: ['IEC 62548', 'IEC 61215', 'NEC Art. 690'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'منظومة طاقة شمسية هجينة (Hybrid PV)',
        titleEn: 'Hybrid Solar PV & Battery System',
        briefAr: 'تصميم منظومة شمسية هجينة 10kW مع بطاريات ليثيوم وحماية DC/AC مانعة للصواعق.',
        briefEn: 'Design a 10kW hybrid solar PV system with lithium battery bank and DC/AC surge protection.',
      ),
      DesignSubTemplate(
        titleAr: 'منظومة ضخ مياه بالطاقة الشمسية',
        titleEn: 'Solar Water Pumping System',
        briefAr: 'تصميم منظومة ألواح شمسية مع انفرتر VFD مخصص لتشغيل مضخة بئر غاطسة 7.5kW.',
        briefEn: 'Design a solar PV array with solar VFD drive for a 7.5kW submersible borewell pump.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'civil',
    nameAr: 'الهندسة المدنية والمعمارية والبنية التحتية',
    nameEn: 'Civil, Architectural & Infrastructure',
    icon: Icons.foundation_rounded,
    color: Color(0xFF4F46E5),
    referenceCodes: ['ACI 318', 'SBC / IBC', 'Eurocode 2'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'قاعدة خرسانية لمعدة/مولد صناعي',
        titleEn: 'Concrete Equipment / Generator Pad',
        briefAr: 'تصميم قاعدة خرسانية مسلحة لمولد كهربائي 250kVA مع عزل اهتزازات وتصريف مياه.',
        briefEn: 'Design a reinforced concrete foundation pad for a 250kVA generator with vibration isolation.',
      ),
      DesignSubTemplate(
        titleAr: 'شبكة تصريف أمطار ومياه رمادية',
        titleEn: 'Stormwater & Drainage Network',
        briefAr: 'تصميم مبدئي لشبكة تصريف أمطار وميول الأنابيب وغرف التفتيش لموقع صناعي.',
        briefEn: 'Preliminary design of stormwater drainage pipes, slopes, and inspection manholes for an industrial site.',
      ),
    ],
  ),
  DesignDisciplineConfig(
    id: 'custom',
    nameAr: 'تخصص مخصص / أخرى',
    nameEn: 'Custom Engineering Field',
    icon: Icons.auto_awesome_mosaic_rounded,
    color: Color(0xFF059669),
    referenceCodes: ['ISO 9001', 'OSHA 1910', 'IEC / IEEE'],
    subTemplates: [
      DesignSubTemplate(
        titleAr: 'تصميم نظام هندسي متكامل مخصص',
        titleEn: 'Custom Integrated Engineering System',
        briefAr: 'تصميم حل هندسي مخصص يجمع متطلبات كهربائية وميكانيكية وتحكم حسب معطيات الموقع.',
        briefEn: 'Design a custom integrated solution combining electrical, mechanical, and control requirements.',
      ),
    ],
  ),
];

DesignDisciplineConfig findDesignDiscipline(String id) {
  return designDisciplines.firstWhere(
    (d) => d.id == id,
    orElse: () => designDisciplines.first,
  );
}
