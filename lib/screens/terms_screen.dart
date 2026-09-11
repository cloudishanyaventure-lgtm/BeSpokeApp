import 'package:flutter/material.dart';

import '../theme.dart';

/// Terms of Use — the full document, replacing the old four-line dialog.

const _sections = <({String title, String body})>[
  (
    title: '1. OUR SERVICES',
    body: 'BeSpoke connects you with a partner design studio that designs and '
        'executes your interior project. The studio is responsible for the design '
        'work, materials and installation; BeSpoke coordinates the relationship '
        'and keeps the record of it in this app. The information provided when '
        'using the Services is not intended for distribution in any jurisdiction '
        'where such distribution would be contrary to law.',
  ),
  (
    title: '2. INTELLECTUAL PROPERTY RIGHTS',
    body: 'We are the owner or the licensee of all intellectual property rights '
        'in our Services, including all source code, databases, software, designs, '
        'text, photographs and graphics (the "Content"), and the trademarks and '
        'logos contained therein (the "Marks"). You are granted a limited, '
        'non-exclusive, non-transferable licence to access the Services for your '
        'personal, non-commercial use. No part of the Services, Content or Marks '
        'may be copied, reproduced or exploited for any commercial purpose without '
        'our express prior written permission.',
  ),
  (
    title: '3. USER REPRESENTATIONS',
    body: 'By using the Services, you represent and warrant that: all information '
        'you submit is true, accurate and complete; you will maintain the accuracy '
        'of such information; you have the legal capacity to agree to these terms; '
        'you are not a minor in your jurisdiction; and you will not use the '
        'Services for any illegal or unauthorised purpose.',
  ),
  (
    title: '4. PROHIBITED ACTIVITIES',
    body: 'You may not access or use the Services for any purpose other than that '
        'for which we make them available. Prohibited activities include: '
        'systematically retrieving data to create a collection or database; '
        'tricking, defrauding or misleading us or other users; circumventing '
        'security-related features; disparaging or harming us or the Services; '
        'uploading viruses or other malicious material; using the Services in an '
        'automated manner; impersonating another user; and any unauthorised '
        'commercial use of the Services.',
  ),
  (
    title: '5. USER GENERATED CONTRIBUTIONS',
    body: 'The Services may invite you to submit content such as your brief, '
        'messages, notes and change requests ("Contributions"). Any Contribution '
        'you transmit will be treated in accordance with our Privacy Policy. You '
        'represent that your Contributions are yours to give, do not infringe the '
        'rights of any third party, and are not unlawful, harassing or otherwise '
        'objectionable.',
  ),
  (
    title: '6. CONTRIBUTION LICENSE',
    body: 'By posting Contributions, you grant us the right to use, store and '
        'share them with the partner studio working on your project, solely to '
        'deliver and improve the Services. You retain full ownership of your '
        'Contributions. We are not liable for any statements made in your '
        'Contributions, and you are solely responsible for them.',
  ),
  (
    title: '7. SERVICES MANAGEMENT',
    body: 'We reserve the right, but not the obligation, to: monitor the Services '
        'for violations of these terms; take appropriate legal action against '
        'violators; restrict or disable any of your Contributions; and otherwise '
        'manage the Services in a manner designed to protect our rights and '
        'facilitate their proper functioning.',
  ),
  (
    title: '8. TERM AND TERMINATION',
    body: 'These terms remain in effect while you use the Services. We may, in '
        'our sole discretion and without notice or liability, deny access to the '
        'Services to any person, or terminate your account, for breach of these '
        'terms or of any applicable law. Ongoing project obligations between you '
        'and the studio survive termination of your app access.',
  ),
  (
    title: '9. MODIFICATIONS AND INTERRUPTIONS',
    body: 'We reserve the right to change, modify or remove the contents of the '
        'Services at any time, and to modify or discontinue all or part of the '
        'Services without notice. We cannot guarantee the Services will be '
        'available at all times; hardware, software or maintenance issues may '
        'result in interruptions, delays or errors, for which we accept no '
        'liability.',
  ),
  (
    title: '10. GOVERNING LAW',
    body: 'These terms and your use of the Services are governed by and construed '
        'in accordance with the laws of India, without regard to conflict of law '
        'principles.',
  ),
  (
    title: '11. DISPUTE RESOLUTION',
    body: 'To expedite resolution, you and BeSpoke agree to first attempt to '
        'negotiate any dispute informally for at least thirty (30) days before '
        'initiating any proceeding. If informal negotiation fails, the dispute '
        'shall be subject to the exclusive jurisdiction of the courts of India.',
  ),
  (
    title: '12. CORRECTIONS',
    body: 'There may be information on the Services that contains typographical '
        'errors, inaccuracies or omissions, including descriptions, pricing and '
        'availability. We reserve the right to correct any errors and to change '
        'or update information at any time, without prior notice.',
  ),
  (
    title: '13. DISCLAIMER',
    body: 'The Services are provided on an as-is and as-available basis. You '
        'agree that your use of the Services is at your sole risk. To the fullest '
        'extent permitted by law, we disclaim all warranties, express or implied, '
        'in connection with the Services, including implied warranties of '
        'merchantability, fitness for a particular purpose and non-infringement.',
  ),
  (
    title: '14. LIMITATIONS OF LIABILITY',
    body: 'In no event will we or our directors, employees or agents be liable '
        'to you or any third party for any direct, indirect, consequential, '
        'exemplary, incidental, special or punitive damages, including lost '
        'profit or data, arising from your use of the Services, even if we have '
        'been advised of the possibility of such damages.',
  ),
  (
    title: '15. INDEMNIFICATION',
    body: 'You agree to defend, indemnify and hold us harmless from and against '
        'any loss, damage, liability, claim or demand, including reasonable '
        "attorneys' fees, made by any third party due to or arising out of your "
        'Contributions, your use of the Services, or your breach of these terms.',
  ),
  (
    title: '16. USER DATA',
    body: 'We will maintain certain data that you transmit to the Services for '
        'the purpose of managing their performance, as well as data relating to '
        'your use of the Services. You are solely responsible for any data you '
        'transmit; we shall have no liability for any loss or corruption of such '
        'data. Write to contact@bespokedesign.in to correct or remove your data.',
  ),
  (
    title: '17. ELECTRONIC COMMUNICATIONS, TRANSACTIONS, AND SIGNATURES',
    body: 'Using the Services, sending us emails and completing forms constitute '
        'electronic communications. You consent to receive electronic '
        'communications, and agree that all agreements, notices, disclosures, '
        'and approvals we provide or you make electronically — including '
        'approving designs and project scope in this app — satisfy any legal '
        'requirement that such communication be in writing.',
  ),
  (
    title: '18. MISCELLANEOUS',
    body: 'These terms constitute the entire agreement between you and us. Our '
        'failure to enforce any provision shall not operate as a waiver. If any '
        'provision is held unlawful or unenforceable, it is severable and does '
        'not affect the remaining provisions. Nothing in these terms shall be '
        'construed to create a partnership, employment or agency relationship '
        'between you and us.',
  ),
  (
    title: '19. CONTACT US',
    body: 'To resolve a complaint regarding the Services, or to receive further '
        'information about their use, contact us at contact@bespokedesign.in.',
  ),
];

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Terms of Use', style: display(18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text('Last updated August 5, 2026',
              style: bodyText(13, color: inkFaint, style: FontStyle.italic)),
          for (final section in _sections) ...[
            const SizedBox(height: 22),
            Text(section.title,
                style: bodyText(13.5, color: ink, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(section.body, style: bodyText(13.5)),
          ],
        ],
      ),
    );
  }
}
