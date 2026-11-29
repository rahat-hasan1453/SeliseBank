import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../design_system/design_system.dart';
import '../dashboard/dashboard_assets.dart';
import '../onboarding/onboarding_ui.dart' show Choice;
import '../transfer/flow_ui.dart';
import 'services_data.dart';
import '../../brand/brand_config.dart';

/// Building blocks for Account Services' conversations: a question whose
/// answer lands as a pin on the same page, the certificate paper, and its
/// Share / Save to Files.

Color _violet(BuildContext context) => context.pn.colors.accent.withAlpha(0xD9);

/// How long a tapped option stays lit, then how long the rest fades.
const pickLit = Duration(milliseconds: 150);
const pickFade = Duration(milliseconds: 180);

/// The question in large type with its options as a glass list of radio
/// rows under it. A tap lights the row violet, the question and the other
/// rows fade and drift down, then [onPick] (the answer lands as a pin).
class PickQuestion<T> extends StatefulWidget {
  const PickQuestion({super.key, required this.title, this.subtitle, required this.items, required this.onPick});
  final String title;
  final String? subtitle;
  final List<Choice<T>> items;
  final ValueChanged<T> onPick;

  @override
  State<PickQuestion<T>> createState() => _PickQuestionState<T>();
}

class _PickQuestionState<T> extends State<PickQuestion<T>> {
  T? _tapped;
  bool _leaving = false;

  void _tap(T v) {
    if (_tapped != null) return;
    HapticFeedback.selectionClick();
    setState(() => _tapped = v);
    Timer(pickLit, () {
      if (!mounted) return;
      setState(() => _leaving = true);
      Timer(pickFade, () {
        if (mounted) widget.onPick(v);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget fading(Widget child) => AnimatedOpacity(
      opacity: _leaving ? 0 : 1,
      duration: pickFade,
      child: AnimatedSlide(offset: Offset(0, _leaving ? .06 : 0), duration: pickFade, child: child),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fading(FlowQuestion(title: widget.title, subtitle: widget.subtitle)),
        const SizedBox(height: 14),
        SpringIn(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white.withValues(alpha: c.isDark ? .11 : .5),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
            ),
            child: Column(
              children: [
                for (final (i, it) in widget.items.indexed) ...[
                  if (i > 0) fading(Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1))),
                  _maybeFade(it.value == _tapped, fading, _OptionRow(item: it, lit: it.value == _tapped, onTap: _tap)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The tapped row stays; the others fade with the question.
  Widget _maybeFade(bool keep, Widget Function(Widget) fading, Widget row) => keep ? row : fading(row);
}

class _OptionRow<T> extends StatelessWidget {
  const _OptionRow({required this.item, required this.lit, required this.onTap});
  final Choice<T> item;
  final bool lit;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: () => onTap(item.value),
      scale: .99,
      semanticLabel: [item.title, ?item.line].join(', '),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: lit ? _violet(context) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: PNTypography.bodySemi.copyWith(color: lit ? Colors.white : c.textPrimary, fontSize: 15),
                  ),
                  if (item.line != null)
                    Text(
                      item.line!,
                      style: PNTypography.caption2.copyWith(
                        color: lit ? Colors.white.withValues(alpha: .8) : c.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: PNMotion.fast,
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: lit ? Colors.white : c.textPrimary.withValues(alpha: .45),
                  width: lit ? 7 : 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A pinned answer that settles in: when [landed], it starts violet and a
/// little larger, then eases back to clear glass. Only on its first build,
/// so pins already there don't animate again.
class LandingPin extends StatelessWidget {
  const LandingPin({super.key, required this.landed, required this.child});
  final bool landed;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: landed ? 0 : 1, end: 1),
    duration: const Duration(milliseconds: 500),
    curve: Curves.easeOutBack,
    builder: (_, t, child) => Transform.scale(
      scale: 1.03 - .03 * t.clamp(0, 1),
      // Violet behind the clear glass, so the answer stays readable as it
      // settles.
      child: Stack(
        children: [
          if (t < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: _violet(context).withValues(alpha: .9 * (1 - t.clamp(0, 1))),
                  ),
                ),
              ),
            ),
          child!,
        ],
      ),
    ),
    child: child,
  );
}

/// The detail under a pin the app answered itself.
const onlyOne = 'Your only one, so we picked it';

/// An info glyph (or [glyph]) and a line, not boxed.
class ServiceNote extends StatelessWidget {
  const ServiceNote(this.text, {super.key, this.glyph = PNGlyph.info, this.top = 14});
  final String text;
  final PNGlyph glyph;
  final double top;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(6, top, 6, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: PNIcon(glyph, size: 15, color: c.textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

// ── The certificate paper ──

const _ink = Color(0xFF1D1A22);
const _muted = Color(0xFF6B6674);
const _brand = Color(0xFF5B2EE0);

/// The certificate as the bank prints it: white paper, the Prime NOW logo,
/// its title and the label/value rows (Solvency: a QR to verify). [large]
/// for the full-size viewer; [onExpand] shows the corner button.
class CertificatePaper extends StatelessWidget {
  const CertificatePaper({super.key, required this.certificate, this.large = false, this.onExpand});
  final Certificate certificate;
  final bool large;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final k = large ? 1.35 : 1.0;
    final label = PNTypography.caption3Semi.copyWith(color: _muted, fontSize: 8.5 * k, letterSpacing: .4);
    final value = PNTypography.caption3Semi.copyWith(color: _ink, fontSize: 9 * k, letterSpacing: 0);
    return Container(
      padding: EdgeInsets.fromLTRB(16 * k, 14 * k, 16 * k, 16 * k),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(DashAssets.logo, height: 22 * k),
                  Text(
                    '${Brand.app}',
                    style: PNTypography.bodySemi.copyWith(color: _brand, fontSize: 13 * k),
                  ),
                ],
              ),
              SizedBox(height: 4 * k),
              Text(
                certificate.cert.document,
                textAlign: TextAlign.center,
                style: PNTypography.caption2Medium.copyWith(
                  color: _ink,
                  fontSize: 9.5 * k,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 12 * k),
              for (final (l, v) in certificate.rows)
                Padding(
                  padding: EdgeInsets.only(bottom: 5 * k),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 120 * k,
                        child: Text(l.toUpperCase(), style: label),
                      ),
                      Expanded(child: Text(v, style: value)),
                    ],
                  ),
                ),
              if (certificate.hasQr) ...[
                SizedBox(height: 6 * k),
                Row(
                  children: [
                    PNIcon(PNGlyph.qrCode, size: 26 * k, color: _ink),
                    SizedBox(width: 6 * k),
                    Text('Scan to verify', style: label.copyWith(letterSpacing: 0)),
                  ],
                ),
              ],
            ],
          ),
          if (onExpand != null)
            Positioned(
              top: 0,
              right: 0,
              child: PNPressable(
                onTap: onExpand,
                scale: .9,
                semanticLabel: 'Open the certificate full size',
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFEDEBF1)),
                  child: const Center(child: PNIcon(PNGlyph.arrowUpRight, size: 15, color: _ink)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// While the certificate is prepared: a paper with shimmering grey lines.
class PaperPlaceholder extends StatefulWidget {
  const PaperPlaceholder({super.key});

  @override
  State<PaperPlaceholder> createState() => _PaperPlaceholderState();
}

class _PaperPlaceholderState extends State<PaperPlaceholder> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Preparing your certificate',
    child: Container(
      height: 230,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, w) in [.5, .9, .7, .85, .6, .8, .45].indexed)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                height: 9,
                width: 280 * w,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: Color.lerp(
                    const Color(0xFFE6E3EC),
                    const Color(0xFFF4F2F7),
                    (((_c.value + i * .12) % 1) - .5).abs() * 2,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

// ── Share and Save to Files ──

/// The certificate as a PDF, laid out like the paper.
Future<Uint8List> certificatePdf(Certificate c) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
  // Poppins has no ৳: the Bengali font draws it.
  final bengali = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansBengali-Regular.ttf'));
  final logo = pw.MemoryImage((await rootBundle.load(DashAssets.logo)).buffer.asUint8List());
  final doc = pw.Document(title: '${c.cert.title} Certificate', author: '${Brand.legal}');
  final label = pw.TextStyle(font: bold, fontSize: 8, color: PdfColor.fromInt(0xFF6B6674), fontFallback: [bengali]);
  final value = pw.TextStyle(font: bold, fontSize: 9.5, color: PdfColor.fromInt(0xFF1D1A22), fontFallback: [bengali]);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Image(logo, height: 30),
              pw.Text(
                '${Brand.app}',
                style: pw.TextStyle(font: bold, fontSize: 18, color: PdfColor.fromInt(0xFF5B2EE0)),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            c.cert.document,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: bold, fontSize: 12, letterSpacing: 1.2),
          ),
          pw.SizedBox(height: 24),
          for (final (l, v) in c.rows)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: 170, child: pw.Text(l.toUpperCase(), style: label)),
                  pw.Expanded(child: pw.Text(v, style: value)),
                ],
              ),
            ),
          if (c.hasQr) ...[
            pw.SizedBox(height: 12),
            pw.Row(
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: 'https://primebank.com.bd/verify/${c.number}',
                  width: 64,
                  height: 64,
                ),
                pw.SizedBox(width: 10),
                pw.Text('Scan to verify', style: label),
              ],
            ),
          ],
          pw.Spacer(),
          pw.Text(
            'This is a system-generated certificate from ${Brand.legal} and needs no signature.',
            style: pw.TextStyle(font: regular, fontSize: 8, color: PdfColor.fromInt(0xFF6B6674)),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

/// The system share sheet with the PDF.
Future<void> shareCertificate(BuildContext context, Certificate c) async {
  try {
    final bytes = await certificatePdf(c);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: c.fileName)],
        fileNameOverrides: [c.fileName],
      ),
    );
  } on Exception {
    if (context.mounted) showPNToast(context, 'Couldn’t share it. Try again.');
  }
}

/// Saves the PDF where the customer picks in Files.
Future<void> saveCertificate(BuildContext context, Certificate c) async {
  try {
    final bytes = await certificatePdf(c);
    final saved = await FilePicker.saveFile(fileName: c.fileName, bytes: bytes, mimeType: 'application/pdf');
    if (saved != null && context.mounted) showPNToast(context, 'Saved to Files');
  } on Exception {
    if (context.mounted) showPNToast(context, 'Couldn’t save it. Try again.');
  }
}

/// Share (primary) and Save to Files (plain text), docked.
class CertificateDock extends StatelessWidget {
  const CertificateDock({super.key, required this.certificate});
  final Certificate certificate;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PNButton(
          label: 'Share',
          icon: PNGlyph.share,
          size: PNButtonSize.lg,
          expand: true,
          onPressed: () => shareCertificate(context, certificate),
        ),
        PNTextButton(label: 'Save to Files', onTap: () => saveCertificate(context, certificate)),
      ],
    ),
  );
}

/// The certificate at a readable size on a dark full screen, with ✕ and the
/// same Share / Save to Files.
Future<void> openCertificateViewer(BuildContext context, Certificate c) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: PNMotion.base,
    reverseTransitionDuration: PNMotion.fast,
    pageBuilder: (ctx, a, _) => FadeTransition(
      opacity: a,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0B14),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              FlowHeader(title: c.cert.title, accent: ' Certificate', onClose: () => Navigator.of(ctx).maybePop()),
              Expanded(
                child: InteractiveViewer(
                  maxScale: 3,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                    children: [CertificatePaper(certificate: c, large: true)],
                  ),
                ),
              ),
              CertificateDock(certificate: c),
            ],
          ),
        ),
      ),
    ),
  ),
);
