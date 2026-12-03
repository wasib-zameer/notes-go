import '../../../../data/models.dart' show asBool, asInt, asStr;

/// The signed-in user's look & feel and note defaults
/// (users/{uid}/settings, cached on the phone for the first frame).
class AppSettings {
  final bool dark;
  final bool grain;
  final bool handTitles;
  final bool keepOffline;
  final bool gridView;
  final bool largeLayout;
  final int nextColor;
  final String desk; // app theme when dark is off: paper | kraft | sage | blush (last three Pro)
  final String titleFont; // hand | sans | serif (Pro)
  final String cardStyle; // scrapbook | tidy | bold (Pro)
  final String defaultPaper; // '' = each new note takes the next colour, else "#RRGGBB"
  final String defaultPattern; // ruled | plain | graph (Pro) | dotted (Pro)
  final int morningMin; // minutes after midnight for "Tomorrow" reminders
  final int eveningMin; // minutes after midnight for "Later today"

  const AppSettings({
    this.dark = false,
    this.grain = true,
    this.handTitles = true,
    this.keepOffline = true,
    this.gridView = true,
    this.largeLayout = false,
    this.nextColor = 1,
    this.desk = 'paper',
    this.titleFont = 'hand',
    this.cardStyle = 'scrapbook',
    this.defaultPaper = '',
    this.defaultPattern = 'ruled',
    this.morningMin = 8 * 60,
    this.eveningMin = 18 * 60,
  });

  AppSettings copyWith({
    bool? dark,
    bool? grain,
    bool? handTitles,
    bool? keepOffline,
    bool? gridView,
    bool? largeLayout,
    int? nextColor,
    String? desk,
    String? titleFont,
    String? cardStyle,
    String? defaultPaper,
    String? defaultPattern,
    int? morningMin,
    int? eveningMin,
  }) =>
      AppSettings(
        dark: dark ?? this.dark,
        grain: grain ?? this.grain,
        handTitles: handTitles ?? this.handTitles,
        keepOffline: keepOffline ?? this.keepOffline,
        gridView: gridView ?? this.gridView,
        largeLayout: largeLayout ?? this.largeLayout,
        nextColor: nextColor ?? this.nextColor,
        desk: desk ?? this.desk,
        titleFont: titleFont ?? this.titleFont,
        cardStyle: cardStyle ?? this.cardStyle,
        defaultPaper: defaultPaper ?? this.defaultPaper,
        defaultPattern: defaultPattern ?? this.defaultPattern,
        morningMin: morningMin ?? this.morningMin,
        eveningMin: eveningMin ?? this.eveningMin,
      );

  factory AppSettings.fromMap(Map<String, dynamic> m) => AppSettings(
        dark: asBool(m['dark']),
        grain: asBool(m['grain'], true),
        handTitles: asBool(m['handTitles'], true),
        keepOffline: asBool(m['keepOffline'], true),
        gridView: asBool(m['gridView'], true),
        largeLayout: asBool(m['largeLayout']),
        nextColor: asInt(m['nextColor'], 1),
        desk: asStr(m['desk'], 'paper'),
        titleFont: asStr(m['titleFont'], asBool(m['handTitles'], true) ? 'hand' : 'sans'),
        cardStyle: asStr(m['cardStyle'], 'scrapbook'),
        defaultPaper: asStr(m['defaultPaper']),
        defaultPattern: asStr(m['defaultPattern'], 'ruled'),
        morningMin: asInt(m['morningMin'], 8 * 60),
        eveningMin: asInt(m['eveningMin'], 18 * 60),
      );

  Map<String, Object?> toMap() => {
        'dark': dark,
        'grain': grain,
        'handTitles': handTitles,
        'keepOffline': keepOffline,
        'gridView': gridView,
        'largeLayout': largeLayout,
        'nextColor': nextColor,
        'desk': desk,
        'titleFont': titleFont,
        'cardStyle': cardStyle,
        'defaultPaper': defaultPaper,
        'defaultPattern': defaultPattern,
        'morningMin': morningMin,
        'eveningMin': eveningMin,
      };
}
