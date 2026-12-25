{{flutter_js}}
{{flutter_build_config}}

(function () {
  // المتصفح الداخلي في بعض الموبايلات مابيعرفش يرسم بكارت الشاشة. لو الشاشة طلعت فاضية مرة، بنرسم بالمعالج.
  var cpu = false;
  try { cpu = localStorage.getItem('drawCpu') === '1'; } catch (_) {}
  _flutter.loader.load({ config: cpu ? { canvasKitForceCpuOnly: true } : {} });
})();
