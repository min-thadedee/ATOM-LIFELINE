import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/strings.dart';

/// In-app terms and privacy notice for the experimental prototype.
///
/// These are prototype notices drafted for exercises. They are not legal
/// advice and must be replaced by counsel-approved documents before any
/// deployment beyond synthetic testing.
enum LegalDocument { terms, privacy }

typedef LegalSection = ({String heading, String body});

const _termsEn = <LegalSection>[
  (
    heading: 'Experimental prototype',
    body: 'LifeLine is an experimental prototype for exercises during telecommunications outages. It is not a certified emergency service, it does not contact police, fire, ambulance or rescue services, and it must not be relied on to save life or property.',
  ),
  (
    heading: 'Permitted use',
    body: 'Use only synthetic test data on networks and devices you control or are authorised to use. Do not enter real emergencies, real personal information or confidential data.',
  ),
  (
    heading: 'Communication modes',
    body: 'Local Network mode sends data over Wi-Fi or a hotspot to a development host. Simulation mode is virtual and transmits nothing. Hardware mode only checks a Meshtastic connection and does not send application messages over radio. No mode is LoRa transmission by this app.',
  ),
  (
    heading: 'No warranty',
    body: 'The software is provided as is, without warranty of availability, delivery, accuracy or fitness for a purpose. Delivery states report only what this app observed.',
  ),
  (
    heading: 'Ownership',
    body: 'Original LifeLine software is subject to the ownership terms in the project IP documents. LoRa, Meshtastic and other third-party technologies remain the property of their owners under their own licences.',
  ),
];

const _privacyEn = <LegalSection>[
  (
    heading: 'What is stored',
    body: 'Messages, SOS test requests, incident history, delivery receipts, settings and any location you choose to attach are stored in a local SQLite database on this device. Data is stored without database encryption.',
  ),
  (
    heading: 'What is shared',
    body: 'Data leaves this device only when you join a Local Network session and send to a participant, or when a host relays to joined participants. Simulation mode keeps data on this device. No cloud service, analytics or advertising service receives data.',
  ),
  (
    heading: 'Location',
    body: 'Location is never collected in the background. It is read once, or entered by hand, only after you confirm consent for a specific message. You can delete stored coordinates from a message on this device. Deletion cannot recall copies already received by others.',
  ),
  (
    heading: 'Operator access',
    body: 'Operator mode requires a provisioned code, expires after 15 minutes and shows incoming SOS records only to the operator view on this device.',
  ),
  (
    heading: 'Your choices',
    body: 'Remove the app or clear its data to delete all local records. Use only synthetic identities and details during exercises.',
  ),
];

extension LegalTitle on LegalDocument {
  String get title =>
      (this == LegalDocument.terms ? 'Terms of use' : 'Privacy notice').tr;
}

List<LegalSection> sections(LegalDocument doc) =>
    doc == LegalDocument.terms ? _termsEn : _privacyEn;

class LegalPage extends StatelessWidget {
  const LegalPage(this.document, {super.key});
  final LegalDocument document;

  static Future<void> open(BuildContext context, LegalDocument document) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => LegalPage(document)));

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        title: Text(document.title),
        shape: const Border(bottom: BorderSide(color: line)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Prototype notice · Version 0.1 · Not legal advice'.tr,
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 16),
                    for (final s in sections(document)) ...[
                      Semantics(
                        header: true,
                        child: Text(s.heading.tr, style: heading),
                      ),
                      const SizedBox(height: 6),
                      Text(s.body.tr),
                      const SizedBox(height: 20),
                    ],
                    if (Strings.language == Language.my)
                      Text(
                        'The English text prevails if translations differ.'.tr,
                        style: const TextStyle(color: muted),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
