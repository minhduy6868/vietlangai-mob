import 'package:flutter/material.dart';

class EthnicPhrase {
  const EthnicPhrase({
    required this.nativeText,
    required this.viMeaning,
    required this.sourceTag,
    this.speakable = true,
  });

  final String nativeText;
  final String viMeaning;
  final String sourceTag;
  final bool speakable;
}

class EthnicProfile {
  const EthnicProfile({
    required this.slug,
    required this.languageCode,
    required this.familyGroup,
    required this.population,
    required this.populationRank,
    required this.scriptName,
    required this.scriptGlyphs,
    required this.aiStatusLabel,
    required this.aiStatusColor,
    required this.corpusStats,
    required this.accentColor,
    required this.highlights,
    required this.supportsMt,
    required this.supportsLangId,
    required this.supportsTts,
    required this.specialModule,
    required this.architectureNote,
    required this.festivalAndArtNote,
    required this.linguisticsNote,
    required this.phrases,
  });

  final String slug;
  final String languageCode;
  final String familyGroup;
  final String population;
  final String populationRank;
  final String scriptName;
  final String scriptGlyphs;
  final String aiStatusLabel;
  final Color aiStatusColor;
  final String corpusStats;
  final Color accentColor;
  final List<String> highlights;
  final bool supportsMt;
  final bool supportsLangId;
  final bool supportsTts;
  final String specialModule;
  final String architectureNote;
  final String festivalAndArtNote;
  final String linguisticsNote;
  final List<EthnicPhrase> phrases;
}

class EthnicEncyclopedia {
  static const int totalVerifiedPairs = 138928;

  static const List<String> familyFilters = [
    'Tất cả',
    'Tai-Kadai',
    'Nam Đảo (Chamic)',
    'Nam Á',
    'Hmong-Mien',
    'Hán-Tạng',
  ];

  static const Map<String, EthnicProfile> profiles = {
    'tay': EthnicProfile(
      slug: 'tay',
      languageCode: 'tyz',
      familyGroup: 'Tai-Kadai',
      population: '~1,85 triệu',
      populationRank: 'Đông thứ 2 VN',
      scriptName: 'Latin (Quốc ngữ) & Nôm Tày cổ',
      scriptGlyphs: 'sl · kh · bjoóc',
      aiStatusLabel: 'NLLB LoRA Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: '21,011 cặp · chrF++ 28.76 / 30.31',
      accentColor: Color(0xFF10B981),
      highlights: ['Hát Then UNESCO', 'Đàn Tính', 'Lễ hội Lồng Tồng'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB LoRA 3-epoch + LangID 97.9%',
      architectureNote:
          'Nhà sàn Tày truyền thống dựng bên sườn đồi hoặc gần suối, kết cấu gỗ nghiến/lim với mái ngói âm dương, chia gian thờ tổ tiên ở trung tâm và bếp lửa giữ ấm quanh năm.',
      festivalAndArtNote:
          'Thực hành Then của người Tày–Nùng–Thái đã được UNESCO ghi danh Di sản văn hóa phi vật thể đại diện nhân loại (2019), gắn với cây đàn Tính 2–3 dây và lễ hội xuống đồng Lồng Tồng đầu xuân.',
      linguisticsNote:
          'Thuộc nhóm Tai Trung tâm (Tai-Kadai), có thanh điệu tương đồng Việt–Thái nhưng giữ nhiều phụ âm kép đặc trưng như sl-, khj-, bj-. Bản NLLB khởi tạo embedding từ vie_Latn + tha_Thai + lao_Laoo.',
      phrases: [
        EthnicPhrase(
          nativeText: 'pù khau ăng ắc bjoóc bâư',
          viMeaning: 'Núi rừng bạt ngàn hoa lá',
          sourceTag: 'Corpus HeyDunaX/tay-vietnamese-nmt',
        ),
        EthnicPhrase(
          nativeText: 'pây nặm tang pây áp',
          viMeaning: 'Đi gánh nước nhân tiện đi tắm',
          sourceTag: 'Corpus HeyDunaX/tay-vietnamese-nmt',
        ),
        EthnicPhrase(
          nativeText: 'Cần nẩy le A lùa ỏi',
          viMeaning: 'Người này là bà thím tôi',
          sourceTag: 'Corpus HeyDunaX/tay-vietnamese-nmt',
        ),
      ],
    ),
    'ede': EthnicProfile(
      slug: 'ede',
      languageCode: 'rad',
      familyGroup: 'Nam Đảo (Chamic)',
      population: '~398 nghìn',
      populationRank: 'Chế độ mẫu hệ',
      scriptName: 'Latin Ê Đê chuẩn hóa',
      scriptGlyphs: 'ƀ · Ƀ · ĕ · ŏ · ŭ',
      aiStatusLabel: 'NLLB LoRA Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: '16,541 cặp · chrF++ 41.96 / 46.82',
      accentColor: Color(0xFFF59E0B),
      highlights: ['Sử thi Đăm Săn', 'Nhà dài mẫu hệ', 'Cồng chiêng UNESCO'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB LoRA 3-epoch + LangID 99.0%',
      architectureNote:
          'Nhà dài Ê Đê (Sang Êđê) làm bằng gỗ tre hướng Bắc–Nam, dài hàng chục mét theo số thế hệ đại gia đình mẫu hệ; cầu thang đực – cầu thang cái chạm hình bầu sữa và vầng trăng khuyết.',
      festivalAndArtNote:
          'Kho tàng sử thi Khan (Đăm Săn, Xinh Nhã), luật tục Kđi và Không gian văn hóa Cồng chiêng Tây Nguyên (Kiệt tác UNESCO), hòa cùng lễ cúng bến nước và rượu cần.',
      linguisticsNote:
          'Ngôn ngữ đa âm tiết (Chamic – Nam Đảo), dùng ký tự đặc thù như ƀ, ĕ, ŏ, ŭ biểu thị âm bật mũi và nguyên âm ngắn. Hệ thống hoán vị ký tự trong textnorm.py giúp tokenizer NLLB giữ nguyên chính tả Ê Đê.',
      phrases: [
        EthnicPhrase(
          nativeText: 'Ama kâo nao pơ sang dlông awan.',
          viMeaning: 'Cha tôi đi nhà dài.',
          sourceTag: 'Corpus NIRVLab/rhade-vietnamese-mt',
        ),
        EthnicPhrase(
          nativeText: 'Mnuih ƀuôn sang bi kbĭn ti knông lăn.',
          viMeaning: 'Dân làng tụ họp nơi vùng đất.',
          sourceTag: 'Corpus NIRVLab/rhade-vietnamese-mt',
        ),
        EthnicPhrase(
          nativeText: 'Êman lĕ sa drei hlô mnơ̆ng ktang snăk hlăm kmrơ̆ng dhông.',
          viMeaning: 'Voi là loài vật rất mạnh mẽ trong rừng sâu.',
          sourceTag: 'Corpus NIRVLab/rhade-vietnamese-mt',
        ),
      ],
    ),
    'cham': EthnicProfile(
      slug: 'cham',
      languageCode: 'cjm',
      familyGroup: 'Nam Đảo (Chamic)',
      population: '~178 nghìn',
      populationRank: 'Văn tự Akhar Thrah',
      scriptName: 'Akhar Thrah (Chăm cổ) & Latin',
      scriptGlyphs: 'ꨀ ꨁ ꨂ ꨃ ꨄ',
      aiStatusLabel: '29.9K Kho từ Chăm',
      aiStatusColor: Color(0xFFA855F7),
      corpusStats: '29,959 cặp Chăm–Việt · LangID 98.9%',
      accentColor: Color(0xFFEC4899),
      highlights: ['Tháp Chăm Po Klong Garai', 'Gốm Bàu Trúc UNESCO', 'Lễ hội Katê'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: '29.9K Chăm Lexicon + Unicode U+AA00',
      architectureNote:
          'Quần thể đền tháp Champa bằng gạch nung không vữa kết dính (Mỹ Sơn, Po Klong Garai, Tháp Nhạn) cùng nhà sàn Chăm mái lá buông ở Ninh Thuận, Bình Thuận.',
      festivalAndArtNote:
          'Lễ hội Katê đầu tháng 7 Chăm lịch, nghệ thuật làm gốm nặn tay Bàu Trúc (UNESCO bảo vệ khẩn cấp) và nghề dệt thổ cẩm Mỹ Nghiệp với hoa văn hình tháp, rồng thần.',
      linguisticsNote:
          'Tiếng Chăm Đông (cjm) sở hữu hệ chữ Abugida Akhar Thrah nguồn gốc Brahmi cổ (Unicode U+AA00–U+AA5F) cùng dạng Latin Rumi. Hệ thống đã tích hợp 29,959 cặp Chăm–Việt sạch từ DiepLuu/cham-viet-dictionary.',
      phrases: [
        EthnicPhrase(
          nativeText: 'aduk bac gandeng krap',
          viMeaning: 'Lớp học im phăng phắc',
          sourceTag: 'Corpus DiepLuu/cham-viet-dictionary',
        ),
        EthnicPhrase(
          nativeText: 'tanâh aia puei',
          viMeaning: 'Làng Gia Pui',
          sourceTag: 'Corpus DiepLuu/cham-viet-dictionary',
        ),
        EthnicPhrase(
          nativeText: 'Katê Po Klong Garai',
          viMeaning: 'Lễ hội Katê tại tháp Po Klong Garai',
          sourceTag: 'Di sản văn hóa Ninh Thuận',
          speakable: false,
        ),
      ],
    ),
    'hmong': EthnicProfile(
      slug: 'hmong',
      languageCode: 'hmn',
      familyGroup: 'Hmong-Mien',
      population: '~1,39 triệu',
      populationRank: 'Đông thứ 6 VN',
      scriptName: 'Chữ H\'Mông Việt Nam (1961)',
      scriptGlyphs: 'tx · nt · z · x · j',
      aiStatusLabel: 'Speech Corpus Ready',
      aiStatusColor: Color(0xFF06B6D4),
      corpusStats: 'Audio VOV + HuggingFace',
      accentColor: Color(0xFF06B6D4),
      highlights: ['Khèn Mông Quốc gia', 'Lễ hội Gầu Tào', 'Vẽ sáp ong vải lanh'],
      supportsMt: false,
      supportsLangId: false,
      supportsTts: true,
      specialModule: 'PhoWhisper / Speech Import',
      architectureNote:
          'Nhà trình tường đất nện dày 40–60 cm mái ngói âm dương chống rét vùng cao Đồng Văn, Bắc Hà, Mù Cang Chải, Sapa; hàng rào đá xếp tay truyền thống.',
      festivalAndArtNote:
          'Lễ hội Gầu Tào cầu phúc – cầu tự ngày xuân, nghệ thuật múa Khèn Mông 6 ống trúc, kỹ thuật trồng lanh – dệt vải – vẽ sáp ong nhuộm chàm hoa văn hình học.',
      linguisticsNote:
          'Hệ thống 7–8 thanh điệu viết bằng phụ âm cuối (không dùng dấu thanh tiếng Việt) theo quy chuẩn chữ H\'Mông Việt Nam 1961, tách biệt hoàn toàn với chữ RPA hải ngoại.',
      phrases: [
        EthnicPhrase(
          nativeText: 'Lễ hội Gầu Tào và tiếng Khèn Mông vùng cao',
          viMeaning: 'Di sản văn hóa phi vật thể tiêu biểu của người H\'Mông',
          sourceTag: 'Hồ sơ văn hóa Ngôn Sắc Việt',
        ),
      ],
    ),
    'jrai': EthnicProfile(
      slug: 'jrai',
      languageCode: 'jra',
      familyGroup: 'Nam Đảo (Chamic)',
      population: '~513 nghìn',
      populationRank: 'Đông nhất Tây Nguyên',
      scriptName: 'Latin Jrai chuẩn Tây Nguyên',
      scriptGlyphs: 'ƀ · č · ñ · ơ̆ · ŭ',
      aiStatusLabel: 'Corpus Verified',
      aiStatusColor: Color(0xFF6366F1),
      corpusStats: '30,757 cặp · LangID 97.9%',
      accentColor: Color(0xFF6366F1),
      highlights: ['Nhà rông Gia Lai', 'Lễ Bỏ mả Pơ thi', 'Tượng nhà mồ'],
      supportsMt: false,
      supportsLangId: true,
      supportsTts: true,
      specialModule: '30.7K Pairs + LangID 97.9%',
      architectureNote:
          'Nhà rông Jrai mái cao vút giữa buôn Plei, nơi sinh hoạt cộng đồng và cất giữ chiêng quý; song hành là nhà sàn dài gia đình mẫu hệ.',
      festivalAndArtNote:
          'Lễ Bỏ mả (Pơ thi) – lễ hội điêu khắc tượng gỗ nhà mồ mộc mạc bằng rìu tay, múa xoang và dàn chiêng Aráp vang vọng đại ngàn Gia Lai, Kon Tum.',
      linguisticsNote:
          'Cùng nhánh Chamic với tiếng Ê Đê nên chia sẻ nhiều cấu trúc từ vựng cơ bản và bảng chữ ƀ, ĕ, ŏ, ŭ. Ngôn Sắc Việt đã tích hợp 30,757 cặp Jrai–Việt cùng mô hình nhận diện LangID đạt 97.9%.',
      phrases: [
        EthnicPhrase(
          nativeText: 'Tơjuh hrơi tơdơi, ia lip truh ƀơi lŏn tơnah.',
          viMeaning: 'Bảy ngày sau, nước lụt tràn đến trên mặt đất.',
          sourceTag: 'Corpus 21uyennt/jarai_vie_bible',
        ),
        EthnicPhrase(
          nativeText: 'Blŭng hlâo, Ơi Adai hrih pơjing adai laih anŭn lŏn tơnah.',
          viMeaning: 'Ban đầu, Đấng Tạo Hóa dựng nên trời và đất.',
          sourceTag: 'Corpus 21uyennt/jarai_vie_bible',
        ),
      ],
    ),
    'bahnar': EthnicProfile(
      slug: 'bahnar',
      languageCode: 'bdq',
      familyGroup: 'Nam Á',
      population: '~286 nghìn',
      populationRank: 'Nhóm Bahnaric lõi',
      scriptName: 'Latin Ba Na (Kon Tum / Bình Định)',
      scriptGlyphs: 'ơ̆ · ư̆ · ĕ · ĭ · pơlĕi',
      aiStatusLabel: 'Corpus + Whisper',
      aiStatusColor: Color(0xFF06B6D4),
      corpusStats: '13,041 cặp + 600 clip Audio',
      accentColor: Color(0xFF0EA5E9),
      highlights: ['Nhà rông Tây Nguyên', 'Trường ca Hơmon', 'Đàn T\'rưng & K\'lông pút'],
      supportsMt: false,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'EAAI24 Corpus + LangID 99.4%',
      architectureNote:
          'Nhà rông Ba Na được xem là biểu tượng kiến trúc đẹp bậc nhất Tây Nguyên với mái tranh dốc đứng hình lưỡi rìu vươn lên trời cao, kết cấu hoàn toàn bằng mây tre gỗ không đinh sắt.',
      festivalAndArtNote:
          'Sử thi Hơmon kể bằng lối hát–nói xuyên đêm bên bếp lửa nhà rông, kết hợp nhạc cụ tre nứa T\'rưng, K\'lông pút, đàn đá và lễ ăn trâu mừng lúa mới.',
      linguisticsNote:
          'Thuộc ngữ hệ Nam Á (nhánh Bahnaric), sử dụng nguyên âm ngắn đánh dấu móc và dấu trăng khuyết (ơ̆, ư̆, ĕ). Bộ dữ liệu EAAI 2024 gồm 12,577 cặp câu cùng 600 clip audio whisper-bdq.',
      phrases: [
        EthnicPhrase(
          nativeText: 'Pơlĕi Kon Druch',
          viMeaning: 'Làng Kon Đruch',
          sourceTag: 'Corpus EAAI 2024 Ba Na–Việt',
        ),
        EthnicPhrase(
          nativeText: 'Năr sơ̆, plềnh weng kơ teh ară jê̆ tơ bơ̆l.',
          viMeaning: 'Ngày xưa, trời và đất vẫn còn gần nhau.',
          sourceTag: 'Corpus EAAI 2024 Ba Na–Việt',
        ),
        EthnicPhrase(
          nativeText: 'Chĭnh sach dơ gưm pôk xuôn plĕi nghê, plĕi nghê truyên thô̆ng',
          viMeaning: 'Chính sách hỗ trợ phát triển làng nghề truyền thống',
          sourceTag: 'Corpus EAAI 2024 Ba Na–Việt',
        ),
      ],
    ),
    'muong': EthnicProfile(
      slug: 'muong',
      languageCode: 'mtq',
      familyGroup: 'Nam Á',
      population: '~1,45 triệu',
      populationRank: 'Đông thứ 3 VN',
      scriptName: 'Latin theo ngữ âm Việt–Mường',
      scriptGlyphs: 'tl · kl · đác · mōl',
      aiStatusLabel: 'Corpus Verified',
      aiStatusColor: Color(0xFF6366F1),
      corpusStats: '27,634 cặp · LangID 96.6%',
      accentColor: Color(0xFF8B5CF6),
      highlights: ['Mo Mường & Đẻ đất đẻ nước', 'Chiêng Mường 12 chiếc', 'Cạp váy hoa văn rồng'],
      supportsMt: false,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'VietMuong 27.6K + LangID 96.6%',
      architectureNote:
          'Nhà sàn hình mai rùa (4 mái uốn cong tượng trưng cho con rùa thần Pùa Rùa trong truyền thuyết Mường Bi – Hòa Bình), quay lưng vào núi hướng nhìn ra cánh đồng thung lũng.',
      festivalAndArtNote:
          'Sử thi Đẻ đất đẻ nước dài hàng vạn câu cùng Di sản Mo Mường đang được đệ trình UNESCO; lễ hội Khai hạ Mường Bi và dàn chiêng đồng 12 chiếc âm vực trầm hùng.',
      linguisticsNote:
          'Cùng nhánh Việt–Mường với tiếng Việt nên giữ lại nhiều phụ âm đầu cổ như tl-, kl-, bl- (vd: măt tlời = mặt trời) từng có trong tiếng Việt cổ thế kỷ XVII.',
      phrases: [
        EthnicPhrase(
          nativeText: 'ngãl ngỡ nhơ măt tlời',
          viMeaning: 'Chói lóa như mặt trời',
          sourceTag: 'Corpus LKAusagi/VietMuong',
        ),
        EthnicPhrase(
          nativeText: 'đác pển thonh dần',
          viMeaning: 'Nước suối chảy nhỏ dần',
          sourceTag: 'Corpus LKAusagi/VietMuong',
        ),
        EthnicPhrase(
          nativeText: 'Mỗi tửa mò pên',
          viMeaning: 'Mỗi người một bên',
          sourceTag: 'Corpus LKAusagi/VietMuong',
        ),
      ],
    ),
    'khmer': EthnicProfile(
      slug: 'khmer',
      languageCode: 'khm',
      familyGroup: 'Nam Á',
      population: '~1,31 triệu',
      populationRank: 'Chữ Khmr Abugida',
      scriptName: 'Chữ Khmer truyền thống (Khmr)',
      scriptGlyphs: 'ក ខ គ ឃ ង',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB khm_Khmr · Script Rule',
      accentColor: Color(0xFFD5A34A),
      highlights: ['Lễ hội Ok Om Bok & Ghe Ngo', 'Sân khấu Dù Kê', 'Chùa Dơi & Chùa Xiêm Cán'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB khm_Khmr + Unicode U+1780',
      architectureNote:
          'Quần thể Chùa Khmer Nam Bộ rực rỡ sắc vàng–đỏ với mái đa tầng chạm khắc thần chim Krud, rắn thần Naga và Sala hội họp là trung tâm giáo dục song ngữ Khmer–Pali.',
      festivalAndArtNote:
          'Ba lễ hội lớn trong năm (Chôl Chnăm Thmây, Sene Dolta, Ok Om Bok cúng trăng và đua ghe Ngo ở Sóc Trăng, Trà Vinh) cùng nghệ thuật sân khấu Dù Kê, Rô Băm và nhạc Ngũ âm Pin Peat.',
      linguisticsNote:
          'Sử dụng chữ Khmer (Abugida không thanh điệu, dải Unicode U+1780–U+17FF) với hệ chân chữ phụ âm kép. NLLB-200 hỗ trợ gốc khm_Khmr và TTS Google đọc trực tiếp mã km.',
      phrases: [
        EthnicPhrase(
          nativeText: 'សួស្តី',
          viMeaning: 'Xin chào',
          sourceTag: 'Từ vựng chuẩn NLLB khm_Khmr',
        ),
        EthnicPhrase(
          nativeText: 'សូមអរគុណ',
          viMeaning: 'Xin cảm ơn',
          sourceTag: 'Từ vựng chuẩn NLLB khm_Khmr',
        ),
      ],
    ),
    'hoa': EthnicProfile(
      slug: 'hoa',
      languageCode: 'zho',
      familyGroup: 'Hán-Tạng',
      population: '~749 nghìn',
      populationRank: 'Chữ Hán (Hans)',
      scriptName: 'Chữ Hán (zho_Hans)',
      scriptGlyphs: '文 化 传 承',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB zho_Hans · Script Rule',
      accentColor: Color(0xFFEF4444),
      highlights: ['Hội quán Chợ Lớn', 'Lễ hội Nguyên Tiêu', 'Lân Sư Rồng & Thư pháp'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB zho_Hans + Unicode U+4E00',
      architectureNote:
          'Hệ thống Hội quán cổ kính (Tuệ Thành, Nghĩa An, Ôn Lăng, Phúc Kiến) tại Chợ Lớn (TP.HCM) và Hội An với gốm trang trí tiểu cảnh, hoành phi câu đối sơn son thếp vàng.',
      festivalAndArtNote:
          'Lễ hội Nguyên Tiêu (Rằm tháng Giêng – Di sản phi vật thể quốc gia tại Quận 5), Lễ vía Thiên Hậu, nghệ thuật múa Lân Sư Rồng Mai Hoa Thung, ca kịch Triều Châu – Quảng Đông và thư pháp.',
      linguisticsNote:
          'Cộng đồng người Hoa tại Việt Nam nói nhiều phương ngữ (Quảng Đông, Triều Châu, Phúc Kiến, Hẹ) và thống nhất văn bản chữ Hán (Unicode U+4E00–U+9FFF). Hệ thống hỗ trợ dịch 2 chiều qua zho_Hans.',
      phrases: [
        EthnicPhrase(
          nativeText: '你好',
          viMeaning: 'Xin chào',
          sourceTag: 'Từ vựng chuẩn NLLB zho_Hans',
        ),
        EthnicPhrase(
          nativeText: '谢谢',
          viMeaning: 'Cảm ơn',
          sourceTag: 'Từ vựng chuẩn NLLB zho_Hans',
        ),
      ],
    ),
    'lao': EthnicProfile(
      slug: 'lao',
      languageCode: 'lao',
      familyGroup: 'Tai-Kadai',
      population: '~17,5 nghìn',
      populationRank: 'Nhóm ít người Tây Bắc',
      scriptName: 'Chữ Lào truyền thống (Laoo)',
      scriptGlyphs: 'ກ ຂ ຄ ງ ຈ',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB lao_Laoo · Script Rule',
      accentColor: Color(0xFF14B8A6),
      highlights: ['Tết té nước Bun Pimay', 'Múa Lăm Vông & Khèn bè', 'Dệt thổ cẩm Na Sang'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB lao_Laoo + Unicode U+0E80',
      architectureNote:
          'Nhà sàn gỗ người Lào tại Điện Biên, Sơn La (bản Na Sang, Mường Và) với kiến trúc cột kèo mở thoáng, mái lợp lá cọ và khung cửi dệt vải lụa đặt dưới gầm sàn.',
      festivalAndArtNote:
          'Tết té nước Bun Pimay vào tháng 4 dương lịch cầu mưa thuận gió hòa, nghi lễ buộc chỉ cổ tay Sukhuan, điệu múa vòng Lăm Vông uyển chuyển và nghệ thuật dệt hoa văn hình rồng – voi.',
      linguisticsNote:
          'Sử dụng bộ chữ Lào Abugida (Unicode U+0E80–U+0EFF), họ Tai-Kadai rất gần với tiếng Tày và Thái ở tầng từ vựng cơ bản. Được NLLB-200 hỗ trợ gốc qua mã lao_Laoo.',
      phrases: [
        EthnicPhrase(
          nativeText: 'ສະບາຍດີ',
          viMeaning: 'Xin chào / Bình an',
          sourceTag: 'Từ vựng chuẩn NLLB lao_Laoo',
        ),
        EthnicPhrase(
          nativeText: 'ຂອບໃຈ',
          viMeaning: 'Cảm ơn',
          sourceTag: 'Từ vựng chuẩn NLLB lao_Laoo',
        ),
      ],
    ),
    'thai': EthnicProfile(
      slug: 'thai',
      languageCode: 'tha',
      familyGroup: 'Tai-Kadai',
      population: '~1,82 triệu',
      populationRank: 'Đông thứ 3 VN',
      scriptName: 'Chữ Thái (tha_Thai)',
      scriptGlyphs: 'ก ข ค ง จ',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB tha_Thai · Script Rule',
      accentColor: Color(0xFF0D9488),
      highlights: ['Xòe Thái UNESCO', 'Mường Lò – Điện Biên', 'Khăn Piêu & Nhà sàn'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB tha_Thai + Unicode U+0E00',
      architectureNote:
          'Nhà sàn gỗ người Thái Đen và Thái Trắng vùng Tây Bắc với mái hình mai rùa, khau cút chạm gỗ đầu hồi và không gian sinh hoạt quanh bếp lửa giữa nhà.',
      festivalAndArtNote:
          'Nghệ thuật Xòe Thái là Di sản văn hóa phi vật thể đại diện của nhân loại (UNESCO), gắn với múa sạp, khèn bè, hát khắp và nghề thêu khăn Piêu rực rỡ.',
      linguisticsNote:
          'Thuộc ngữ hệ Tai-Kadai (Unicode U+0E00–U+0E7F), có thanh điệu và lớp từ vựng chung với tiếng Tày và tiếng Lào. Được NLLB-200 hỗ trợ gốc qua mã tha_Thai.',
      phrases: [
        EthnicPhrase(
          nativeText: 'สวัสดีครับ',
          viMeaning: 'Xin chào',
          sourceTag: 'Từ vựng chuẩn NLLB tha_Thai',
        ),
        EthnicPhrase(
          nativeText: 'ขอบคุณมาก',
          viMeaning: 'Cảm ơn rất nhiều',
          sourceTag: 'Từ vựng chuẩn NLLB tha_Thai',
        ),
      ],
    ),
    'quang-dong': EthnicProfile(
      slug: 'quang-dong',
      languageCode: 'yue',
      familyGroup: 'Hán-Tạng',
      population: '~500 nghìn (Chợ Lớn)',
      populationRank: 'Phương ngữ Hoa Nam Bộ',
      scriptName: 'Chữ Hán phồn thể (yue_Hant)',
      scriptGlyphs: '廣 東 傳 承',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB yue_Hant · Hant',
      accentColor: Color(0xFFE11D48),
      highlights: ['Ca kịch Quảng Đông', 'Hội quán Tuệ Thành', 'Ẩm thực Dimsum Chợ Lớn'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB yue_Hant + TTS zh-TW',
      architectureNote:
          'Kiến trúc hội quán Tuệ Thành (Chùa Bà Thiên Hậu) tại Chợ Lớn với mái ngói lưu ly, phù điêu gốm Cây Mai và hoành phi chữ Hán phồn thể.',
      festivalAndArtNote:
          'Nghệ thuật Việt khúc (ca kịch Quảng Đông), lễ rước kiệu Bà Thiên Hậu, múa lân sư rồng và truyền thống ẩm thực điểm tâm sáng Chợ Lớn.',
      linguisticsNote:
          'Tiếng Quảng Đông giữ lại nhiều thanh điệu và phụ âm cuối cổ (-p, -t, -k) tương đồng với lớp từ Hán–Việt. NLLB-200 hỗ trợ trực tiếp mã yue_Hant.',
      phrases: [
        EthnicPhrase(
          nativeText: '你好，好高興認識你',
          viMeaning: 'Xin chào, rất vui được biết bạn',
          sourceTag: 'Từ vựng chuẩn NLLB yue_Hant',
        ),
        EthnicPhrase(
          nativeText: '多謝晒',
          viMeaning: 'Cảm ơn nhiều lắm',
          sourceTag: 'Từ vựng chuẩn NLLB yue_Hant',
        ),
      ],
    ),
    'shan': EthnicProfile(
      slug: 'shan',
      languageCode: 'shn',
      familyGroup: 'Tai-Kadai',
      population: 'Nhánh Tai Tây Nam',
      populationRank: 'Chữ Shan (Mymr)',
      scriptName: 'Chữ Shan / Myanmar (shn_Mymr)',
      scriptGlyphs: 'ၵ ၶ င ၸ သ',
      aiStatusLabel: 'NLLB Native Ready',
      aiStatusColor: Color(0xFF10B981),
      corpusStats: 'Native NLLB shn_Mymr · Script Rule',
      accentColor: Color(0xFF0284C7),
      highlights: ['Ngữ hệ Tai-Kadai', 'Văn tự Shan Mymr', 'Đối chiếu Tày–Thái–Lào'],
      supportsMt: true,
      supportsLangId: true,
      supportsTts: true,
      specialModule: 'NLLB shn_Mymr + Unicode U+1000',
      architectureNote:
          'Nhà sàn gỗ và chùa cổ theo truyền thống Tai Tây Nam với mái đa tầng chạm khắc hoa văn thực vật và nơi lưu giữ kinh sách chữ Shan.',
      festivalAndArtNote:
          'Lễ hội Poi Sang Long, múa trống dài truyền thống và nghệ thuật hát đối đáp dân gian vùng biên giới Tây Bắc – Thượng Miến.',
      linguisticsNote:
          'Tiếng Shan (Unicode U+1000–U+109F) thuộc nhóm Tai Tây Nam, cùng nguồn gốc ngữ âm Tai-Kadai với tiếng Tày, Thái và Lào; NLLB-200 hỗ trợ trực tiếp mã shn_Mymr.',
      phrases: [
        EthnicPhrase(
          nativeText: 'မႂ်ႇသုင်ၶႃႈ',
          viMeaning: 'Xin chào',
          sourceTag: 'Từ vựng chuẩn NLLB shn_Mymr',
        ),
        EthnicPhrase(
          nativeText: 'ယိၼ်းၸူမ်းၶႃႈ',
          viMeaning: 'Cảm ơn',
          sourceTag: 'Từ vựng chuẩn NLLB shn_Mymr',
        ),
      ],
    ),
  };

  static EthnicProfile? bySlug(String slug) => profiles[slug];
}
