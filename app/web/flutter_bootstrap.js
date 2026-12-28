{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Emojis und fremde Schriftzeichen vom eigenen Server statt von fonts.gstatic.com.
    // Die Dateien holt scripts/web-fonts.sh.
    fontFallbackBaseUrl: "fonts/",
  },
});
