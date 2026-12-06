{{flutter_js}}
{{flutter_build_config}}

// CanvasKit грузим из самой сборки, а не с www.gstatic.com — так надёжнее.
_flutter.loader.load({
  config: { canvasKitBaseUrl: "canvaskit/" },
});
