import 'package:flutter/material.dart';

import '../data/ads.dart';

/// Tells [AdBannerSpace] when a page or a sheet covers its screen.
final adRouteObserver = RouteObserver<ModalRoute<void>>();

/// The banner's place at the bottom of a summary screen. The banner itself
/// is a native view over the Flutter view (Ads.kt); this keeps its room
/// empty, shows it while the screen is on top and hides it under a sheet,
/// a dialog or the next page. Takes no room where there are no ads.
class AdBannerSpace extends StatefulWidget {
  const AdBannerSpace({super.key});

  @override
  State<AdBannerSpace> createState() => _AdBannerSpaceState();
}

class _AdBannerSpaceState extends State<AdBannerSpace> with RouteAware {
  double _height = 0;
  ModalRoute<void>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route && route != null) {
      if (_route != null) adRouteObserver.unsubscribe(this);
      _route = route;
      adRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPush() => _show();

  @override
  void didPopNext() => _show();

  @override
  void didPushNext() => Ads.instance.hideBanner();

  @override
  void didPop() => Ads.instance.hideBanner();

  Future<void> _show() async {
    final height = await Ads.instance.showBanner();
    if (!mounted) return;
    // Covered meanwhile: hide it again.
    if (!(_route?.isCurrent ?? false)) {
      Ads.instance.hideBanner();
    }
    // The room stays once taken, so nothing jumps when it hides.
    if (height > _height) setState(() => _height = height);
  }

  @override
  void dispose() {
    adRouteObserver.unsubscribe(this);
    Ads.instance.hideBanner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: _height);
}
