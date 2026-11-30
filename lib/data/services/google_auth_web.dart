import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

Widget? buildGoogleWebSignInButton({required bool isRegister}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final available =
          constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : 300.0;
      // GIS web button requires 200..400px; match container width so mobile never overflows.
      final width = available.clamp(200.0, 360.0).floorToDouble();
      return Center(
        child: SizedBox(
          width: width,
          height: 46,
          child: ClipRect(
            child: web.renderButton(
              configuration: web.GSIButtonConfiguration(
                type: web.GSIButtonType.standard,
                theme: web.GSIButtonTheme.outline,
                size: web.GSIButtonSize.large,
                shape: web.GSIButtonShape.rectangular,
                text: isRegister
                    ? web.GSIButtonText.signupWith
                    : web.GSIButtonText.continueWith,
                logoAlignment: web.GSIButtonLogoAlignment.center,
                minimumWidth: width,
                locale: 'vi',
              ),
            ),
          ),
        ),
      );
    },
  );
}
