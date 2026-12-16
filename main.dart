import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const kBg = Color(0xFF0D1019);
const kCard = Color(0xFF232840);
const kCard2 = Color(0xFF353C5A);
const kBlue = Color(0xFF2B4380);
const kLine = Color(0xFF6F9FD8);
const kAccent = Color(0xFFFFC53D);
const kOrange = Color(0xFFF5A623);
const kText2 = Color(0xFFEEF0FA);
const kGreen = Color(0xFF2ECC40);
const kRed = Color(0xFFFF8A80);

const String kPayId = '2984756';
const String kPayName = 'COUPON WINNERS';

String emailFromPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  return '$digits@couponwinnerbet.app';
}

String fmtDate(DateTime d) {
  final day = d.day.toString().padLeft(2, '0');
  final month = d.month.toString().padLeft(2, '0');
  return '$day/$month/${d.year}';
}

String stamp(DateTime d) {
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return 'Publié le ${fmtDate(d)} à ${h}h$m';
}

void openUrl(String url) {
  launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

String friendlyError(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Ce numéro a déjà un compte.';
      case 'weak-password':
        return 'Mot de passe trop court (6 caractères minimum).';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return 'Numéro ou mot de passe incorrect.';
      case 'network-request-failed':
        return 'Pas de connexion internet.';
    }
    return e.message ?? 'Erreur de connexion.';
  }
  if (e is FirebaseException && e.code == 'permission-denied') {
    return 'Accès refusé.';
  }
  return 'Une erreur est survenue. Réessayez.';
}

class Me {
  final String uid;
  final Map<String, dynamic> data;
  Me(this.uid, this.data);
  String get name => (data['name'] ?? '').toString();
  String get phone => (data['phone'] ?? '').toString();
  String get shortId => uid.substring(0, 6).toUpperCase();
  bool get isAdmin => data['role'] == 'admin';
  DateTime? get premiumUntil {
    final v = data['premiumUntil'];
    return v is Timestamp ? v.toDate() : null;
  }

  bool get isPremium {
    final d = premiumUntil;
    return d != null && d.isAfter(DateTime.now());
  }
}

// ---------- Petits composants ----------

class CardBox extends StatelessWidget {
  final Widget child;
  final Color? border;
  const CardBox({super.key, required this.child, this.border});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(12),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: child,
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const Tag(this.text, {super.key, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(text,
          style:
              TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class Field extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? type;
  final int maxLines;
  const Field({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.obscure = false,
    this.type,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: type,
          maxLines: obscure ? 1 : maxLines,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFC3CAE6)),
            filled: true,
            fillColor: kCard,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: kLine),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: kAccent, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class YellowButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool busy;
  const YellowButton(
      {super.key, required this.text, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: kAccent,
          foregroundColor: kBg,
          disabledBackgroundColor: kCard2,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Text(text,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

Widget authScaffold(Widget child) {
  return Scaffold(
    appBar: AppBar(
      backgroundColor: kBlue,
      toolbarHeight: 64,
      title: const Icon(Icons.confirmation_number_outlined,
          color: kAccent, size: 36),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

// ---------- Connexion / inscription ----------

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return MainShell(user: user);
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final pass = TextEditingController();
  bool busy = false;
  String? error;

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailFromPhone(phone.text),
        password: pass.text,
      );
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return authScaffold(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text('Connexion',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const Text('Retrouvez vos coupons du jour.',
              style: TextStyle(fontSize: 14, color: kText2)),
          const SizedBox(height: 20),
          Field(
              label: 'Numéro de téléphone',
              hint: 'Votre numéro',
              controller: phone,
              type: TextInputType.phone),
          const SizedBox(height: 14),
          Field(
              label: 'Mot de passe',
              hint: 'Votre mot de passe',
              controller: pass,
              obscure: true),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!, style: const TextStyle(color: kRed)),
            ),
          const SizedBox(height: 20),
          YellowButton(text: 'Se connecter', busy: busy, onPressed: submit),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SignupScreen())),
              child: const Text('Pas encore de compte ? Créer un compte',
                  style: TextStyle(color: kAccent)),
            ),
          ),
        ],
      ),
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final pass = TextEditingController();
  final pass2 = TextEditingController();
  bool age = false;
  bool busy = false;
  String? error;

  Future<void> submit() async {
    final digits = phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    String? problem;
    if (name.text.trim().isEmpty) {
      problem = 'Entrez votre nom complet.';
    } else if (digits.length < 8) {
      problem = 'Entrez un numéro de téléphone valide.';
    } else if (pass.text.length < 6) {
      problem = 'Mot de passe trop court (6 caractères minimum).';
    } else if (pass.text != pass2.text) {
      problem = 'Les mots de passe ne sont pas identiques.';
    } else if (!age) {
      problem = 'Vous devez confirmer avoir 18 ans ou plus.';
    }
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailFromPhone(phone.text),
        password: pass.text,
      );
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({
          'name': name.text.trim(),
          'phone': phone.text.trim(),
          'role': 'user',
          'premiumUntil': null,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        await cred.user!.delete();
        rethrow;
      }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return authScaffold(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Créer mon compte',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const Text('Accédez gratuitement au coupon du jour.',
              style: TextStyle(fontSize: 14, color: kText2)),
          const SizedBox(height: 16),
          Field(label: 'Nom complet', hint: 'Votre nom', controller: name),
          const SizedBox(height: 14),
          Field(
              label: 'Numéro de téléphone',
              hint: 'Votre numéro',
              controller: phone,
              type: TextInputType.phone),
          const SizedBox(height: 14),
          Field(
              label: 'Mot de passe',
              hint: 'Au moins 6 caractères',
              controller: pass,
              obscure: true),
          const SizedBox(height: 14),
          Field(
              label: 'Confirmer le mot de passe',
              hint: 'Répétez le mot de passe',
              controller: pass2,
              obscure: true),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: age,
                activeColor: kAccent,
                checkColor: kBg,
                onChanged: (v) => setState(() => age = v ?? false),
              ),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                      'Je confirme avoir 18 ans ou plus et j’accepte les conditions d’utilisation.',
                      style: TextStyle(fontSize: 13, color: kText2)),
                ),
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error!, style: const TextStyle(color: kRed)),
            ),
          const SizedBox(height: 16),
          YellowButton(text: 'Créer mon compte', busy: busy, onPressed: submit),
          const SizedBox(height: 8),
          const Center(
            child: Text('Votre ID personnel sera créé automatiquement.',
                style: TextStyle(fontSize: 13, color: kText2)),
          ),
        ],
      ),
    );
  }
}

// ---------- Application principale ----------

class MainShell extends StatefulWidget {
  final User user;
  const MainShell({super.key, required this.user});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  bool synced = false;
  bool updateChecked = false;

  @override
  Widget build(BuildContext context) {
    final ref =
        FirebaseFirestore.instance.collection('users').doc(widget.user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final doc = snap.data;
        if (doc == null || !doc.exists) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final me = Me(widget.user.uid, doc.data() ?? {});
        if (!synced) {
          synced = true;
          syncNotifications(me);
        }
        if (!updateChecked) {
          updateChecked = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) checkUpdate(context);
          });
        }
        return Scaffold(
          appBar: AppBar(
            backgroundColor: kBlue,
            toolbarHeight: 64,
            title: const Icon(Icons.confirmation_number_outlined,
                color: kAccent, size: 36),
            actions: [
              if (me.isPremium)
                HeaderPill(
                  text: premiumLabel(me),
                  filled: false,
                  onTap: () => setState(() => index = 1),
                )
              else
                HeaderPill(
                  text: 'Passer en Premium',
                  filled: true,
                  onTap: () => setState(() => index = 1),
                ),
            ],
          ),
          body: IndexedStack(
            index: index,
            children: [
              HomePage(me: me, onSubscribe: () => setState(() => index = 1)),
              SubscribePage(me: me),
              ProfilePage(me: me),
              if (me.isAdmin) const AdminPage(),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: index,
            onTap: (i) => setState(() => index = i),
            type: BottomNavigationBarType.fixed,
            backgroundColor: kBlue,
            selectedItemColor: kAccent,
            unselectedItemColor: Colors.white,
            items: [
              BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined), label: 'Accueil'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.star_border), label: 'Abonnement'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline), label: 'Profil'),
              if (me.isAdmin)
                const BottomNavigationBarItem(
                    icon: Icon(Icons.admin_panel_settings_outlined),
                    label: 'Admin'),
            ],
          ),
        );
      },
    );
  }
}

// ---------- Coupons ----------

class CouponView extends StatelessWidget {
  final Map<String, dynamic> data;
  const CouponView({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final mode = data['mode'];
    if (mode == 'code') {
      final code = (data['code'] ?? '').toString();
      return Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Code de réservation',
                    style: TextStyle(fontSize: 13, color: kText2)),
                SelectableText(code,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: kAccent)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copier',
            icon: const Icon(Icons.copy, color: kAccent),
            onPressed: () => Clipboard.setData(ClipboardData(text: code)),
          ),
        ],
      );
    }
    if (mode == 'photo') {
      try {
        final bytes = base64Decode((data['photo'] ?? '').toString());
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(bytes, fit: BoxFit.contain),
        );
      } catch (_) {
        return const Text('Photo indisponible.',
            style: TextStyle(color: kText2));
      }
    }
    final List<dynamic> events = (data['events'] as List<dynamic>?) ?? [];
    if (events.isEmpty) {
      return const Text('Aucun match.', style: TextStyle(color: kText2));
    }
    final rows = <Widget>[];
    for (final e in events) {
      final m = e as Map<String, dynamic>;
      rows.add(
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: kCard2))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((m['match'] ?? '').toString(),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    if ((m['pick'] ?? '').toString().isNotEmpty)
                      Text((m['pick'] ?? '').toString(),
                          style:
                              const TextStyle(fontSize: 13, color: kText2)),
                  ],
                ),
              ),
              if ((m['odd'] ?? '').toString().isNotEmpty)
                Tag((m['odd'] ?? '').toString(), bg: kCard2, fg: kOrange),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class LatestCoupon extends StatelessWidget {
  final String collection;
  const LatestCoupon({super.key, required this.collection});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .orderBy('createdAt', descending: true)
          .limit(6)
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Text('Impossible de charger le coupon.',
              style: TextStyle(color: kRed));
        }
        final qs = snap.data;
        if (qs == null) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (qs.docs.isEmpty) {
          return const Text('Aucun coupon publié pour le moment.',
              style: TextStyle(color: kText2));
        }
        final items = <Widget>[];
        for (final doc in qs.docs) {
          final d = doc.data();
          final t = d['createdAt'];
          final label = t is Timestamp ? stamp(t.toDate()) : 'À l’instant';
          if (items.isNotEmpty) {
            items.add(const Divider(height: 24, color: kCard2));
          }
          items.add(Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFFC3CAE6))));
          items.add(const SizedBox(height: 4));
          items.add(CouponView(data: d));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: items,
        );
      },
    );
  }
}

class HomePage extends StatelessWidget {
  final Me me;
  final VoidCallback onSubscribe;
  const HomePage({super.key, required this.me, required this.onSubscribe});

  @override
  Widget build(BuildContext context) {
    final until = me.premiumUntil;
    final Widget premiumBlock;
    if (me.isPremium || me.isAdmin) {
      premiumBlock = CardBox(
        border: kLine,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Coupon Premium',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: kOrange)),
                Tag('PREMIUM', bg: kAccent, fg: kBg),
              ],
            ),
            SizedBox(height: 10),
            LatestCoupon(collection: 'premiumCoupons'),
          ],
        ),
      );
    } else {
      premiumBlock = CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.lock_outline, color: kAccent),
                SizedBox(width: 10),
                Text('Coupons Premium',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
                '1 200 FC / jour · 5 000 FC / semaine · 30 000 FC / mois',
                style: TextStyle(fontSize: 13, color: kText2)),
            const SizedBox(height: 12),
            YellowButton(text: 'S’abonner', onPressed: onSubscribe),
          ],
        ),
      );
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('announcements')
          .orderBy('createdAt', descending: true)
          .limit(8)
          .snapshots(),
      builder: (context, annSnap) {
        final docs = annSnap.data?.docs ?? [];
        List<Map<String, dynamic>> pick(String slot) => [
              for (final d in docs)
                if (d.data()['slot'] == slot) d.data()
            ];
        final top = pick('top');
        final mid = pick('middle');
        final recruit = pick('recruit');
        return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Bonjour, ${me.name}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
              color: kCard2, borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(me.isPremium ? 'Compte Premium' : 'Compte gratuit',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              Text(
                  (me.isPremium && until != null)
                      ? 'Jusqu’au ${fmtDate(until)}'
                      : 'Passez en Premium',
                  style: const TextStyle(fontSize: 13, color: kText2)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (top.isNotEmpty) ...[
          AnnouncementCarousel(items: top),
          const SizedBox(height: 12),
        ],
        const CardBox(
          border: kLine,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Coupon du jour',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: kOrange)),
                  Tag('GRATUIT', bg: kGreen, fg: kBg),
                ],
              ),
              SizedBox(height: 10),
              LatestCoupon(collection: 'freeCoupons'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final a in mid) ...[
          AnnouncementCard(data: a),
          const SizedBox(height: 12),
        ],
        premiumBlock,
        for (final a in recruit) ...[
          const SizedBox(height: 12),
          AnnouncementCard(data: a, recruit: true),
        ],
        const SizedBox(height: 16),
        const Text(
          'Jeu réservé aux 18 ans et plus. Jouez avec modération.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFFC3CAE6)),
        ),
      ],
    );
      },
    );
  }
}

// ---------- Abonnement ----------

class SubscribePage extends StatefulWidget {
  final Me me;
  const SubscribePage({super.key, required this.me});

  @override
  State<SubscribePage> createState() => _SubscribePageState();
}

class _SubscribePageState extends State<SubscribePage> {
  static const List<List<String>> plans = [
    ['day', '1 jour', '1 200 FC'],
    ['week', '1 semaine', '5 000 FC'],
    ['month', '1 mois', '30 000 FC'],
  ];
  String plan = 'week';
  final code = TextEditingController();
  bool busy = false;
  String? info;

  Future<void> send() async {
    if (code.text.trim().isEmpty) {
      setState(() => info = 'Entrez le code de validation.');
      return;
    }
    setState(() {
      busy = true;
      info = null;
    });
    String? result;
    try {
      final me = widget.me;
      await FirebaseFirestore.instance.collection('requests').add({
        'uid': me.uid,
        'name': me.name,
        'phone': me.phone,
        'shortId': me.shortId,
        'plan': plan,
        'code': code.text.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      code.clear();
      result = 'Code envoyé à l’administrateur.';
    } catch (e) {
      result = friendlyError(e);
    }
    if (mounted) {
      setState(() {
        busy = false;
        info = result;
      });
    }
  }

  int createdMs(Map<String, dynamic> d) {
    final t = d['createdAt'];
    return t is Timestamp ? t.millisecondsSinceEpoch : 1 << 50;
  }

  Widget planTile(List<String> p) {
    final selected = plan == p[0];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => plan = p[0]),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? kCard2 : kCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? kAccent : kLine, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              if (selected) const Icon(Icons.check, color: kAccent, size: 20),
              if (selected) const SizedBox(width: 8),
              Text(p[1],
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(p[2],
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: kOrange)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Abonnement Premium',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        for (final p in plans) planTile(p),
        CardBox(
          border: kLine,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ID à donner au vendeur',
                        style: TextStyle(fontSize: 12, color: kText2)),
                    const Text(kPayId,
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: kAccent)),
                    const Text('Nom : $kPayName',
                        style: TextStyle(fontSize: 13, color: kText2)),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () =>
                    Clipboard.setData(const ClipboardData(text: kPayId)),
                style: OutlinedButton.styleFrom(
                    foregroundColor: kAccent,
                    side: const BorderSide(color: kAccent)),
                child: const Text('Copier'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Comment s’abonner',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Text('1. Donnez cet ID au vendeur agréé Winner.',
                  style: TextStyle(fontSize: 13, color: kText2)),
              Text('2. Faites votre versement du montant choisi.',
                  style: TextStyle(fontSize: 13, color: kText2)),
              Text('3. Envoyez ensuite le code de validation.',
                  style: TextStyle(fontSize: 13, color: kText2)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Field(
            label: 'Code de validation',
            hint: 'Entrez le code de validation',
            controller: code),
        const SizedBox(height: 12),
        YellowButton(
            text: 'Envoyer à l’administrateur', busy: busy, onPressed: send),
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(info!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: kText2)),
          ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('requests')
              .where('uid', isEqualTo: me.uid)
              .snapshots(),
          builder: (context, snap) {
            final qs = snap.data;
            if (qs == null || qs.docs.isEmpty) {
              return const SizedBox.shrink();
            }
            final docs = qs.docs.toList();
            docs.sort((a, b) => createdMs(b.data()).compareTo(createdMs(a.data())));
            final st = docs.first.data()['status'];
            String label = 'en attente de validation';
            if (st == 'approved') label = 'validé';
            if (st == 'rejected') label = 'refusé';
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Dernière demande : $label',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            );
          },
        ),
      ],
    );
  }
}

// ---------- Profil ----------

class InfoPage extends StatelessWidget {
  final String title;
  final Map<String, List<String>> sections;
  const InfoPage({super.key, required this.title, required this.sections});

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    sections.forEach((heading, lines) {
      blocks.add(
        CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(heading,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: kOrange)),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('• $line',
                      style: const TextStyle(fontSize: 13, color: kText2)),
                ),
            ],
          ),
        ),
      );
      blocks.add(const SizedBox(height: 12));
    });
    return Scaffold(
      appBar: AppBar(backgroundColor: kBlue, title: Text(title)),
      body: ListView(padding: const EdgeInsets.all(16), children: blocks),
    );
  }
}

class ProfilePage extends StatelessWidget {
  final Me me;
  const ProfilePage({super.key, required this.me});

  Widget infoRow(String label, String value, {Color color = Colors.white}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: kText2)),
          Text(value,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  Widget menuRow(BuildContext context, IconData icon, String text,
      Map<String, List<String>> sections) {
    return ListTile(
      leading: Icon(icon, color: kAccent),
      title: Text(text, style: const TextStyle(fontSize: 15)),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFFC3CAE6)),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => InfoPage(title: text, sections: sections))),
    );
  }

  Widget contactBtn(IconData icon, String label, String url) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: () => openUrl(url),
        customBorder: const CircleBorder(),
        child: Container(
          width: 64,
          height: 64,
          decoration:
              const BoxDecoration(color: kCard2, shape: BoxShape.circle),
          child: Icon(icon, color: kAccent, size: 30),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final until = me.premiumUntil;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CardBox(
          child: Row(
            children: [
              const CircleAvatar(
                  radius: 28,
                  backgroundColor: kCard2,
                  child: Icon(Icons.person, color: Colors.white, size: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(me.phone,
                        style: const TextStyle(fontSize: 13, color: kText2)),
                  ],
                ),
              ),
              if (me.isPremium)
                const Tag('PREMIUM', bg: kAccent, fg: kBg)
              else
                const Tag('GRATUIT', bg: kCard2, fg: Colors.white),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardBox(
          child: Column(
            children: [
              infoRow(
                  'Abonnement', me.isPremium ? 'Premium' : 'Compte gratuit'),
              infoRow('Fin de l’abonnement',
                  until == null ? 'Aucune' : fmtDate(until)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
              color: kCard, borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.notifications_none, color: kAccent),
                title: const Text('Notifications',
                    style: TextStyle(fontSize: 15)),
                trailing:
                    const Icon(Icons.chevron_right, color: Color(0xFFC3CAE6)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => NotificationsPage(me: me))),
              ),
              const Divider(height: 1, color: kCard2),
              menuRow(context, Icons.description_outlined,
                  'Conditions d’utilisation', {
                'Conditions d’utilisation': [
                  'Application réservée aux personnes de 18 ans ou plus.',
                  'Les coupons sont des pronostics : aucun gain n’est garanti.',
                  'Chaque utilisateur est responsable de ses mises.',
                ],
              }),
              const Divider(height: 1, color: kCard2),
              menuRow(context, Icons.verified_user_outlined,
                  'Règles de l’application', {
                'Règles de l’application': [
                  'Un seul compte par personne.',
                  'Ne partagez pas votre compte ni vos coupons Premium.',
                  'L’abonnement s’active après validation par l’administrateur.',
                  'Jouez avec modération.',
                ],
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardBox(
          child: Column(
            children: [
              const Text('Contactez-nous 24h/24, 7j/7',
                  style: TextStyle(fontSize: 13, color: kText2)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  contactBtn(Icons.phone, 'Appeler', 'tel:0810373610'),
                  const SizedBox(width: 24),
                  contactBtn(Icons.chat, 'WhatsApp',
                      'https://wa.me/243810373610?s=t'),
                  const SizedBox(width: 24),
                  contactBtn(Icons.facebook, 'Facebook',
                      'https://www.facebook.com/profile.php?id=61591362936612'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => FirebaseAuth.instance.signOut(),
          style: OutlinedButton.styleFrom(
              foregroundColor: kRed,
              side: const BorderSide(color: kRed),
              minimumSize: const Size.fromHeight(44)),
          child: const Text('Se déconnecter'),
        ),
        const SizedBox(height: 16),
        const Text(
          'Le jeu peut créer une dépendance et nuire à la santé psychologique. Réservé aux personnes de 18 ans et plus. Jouez avec modération.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: kText2),
        ),
        const SizedBox(height: 6),
        const Text('© 2026 Coupon Winner Bet. Tous droits réservés.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFFC3CAE6))),
      ],
    );
  }
}

// ---------- Panneau administrateur ----------

Widget segButton(String text, bool on, VoidCallback tap) {
  return InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? kCard2 : kCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: on ? kAccent : kLine, width: on ? 2 : 1),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: on ? kAccent : Colors.white)),
    ),
  );
}

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 6,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            indicatorColor: kAccent,
            labelColor: kAccent,
            unselectedLabelColor: Colors.white,
            tabs: [
              Tab(text: 'Abonnements'),
              Tab(text: 'Publier'),
              Tab(text: 'Annonces'),
              Tab(text: 'Coupons'),
              Tab(text: 'Utilisateurs'),
              Tab(text: 'Mise à jour'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                AdminRequests(),
                AdminPublish(),
                AdminAnnouncements(),
                AdminCoupons(),
                AdminUsers(),
                AdminUpdate(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminRequests extends StatelessWidget {
  const AdminRequests({super.key});

  static const Map<String, String> planNames = {
    'day': '1 jour',
    'week': '1 semaine',
    'month': '1 mois',
  };
  static const Map<String, String> planPrices = {
    'day': '1 200 FC',
    'week': '5 000 FC',
    'month': '30 000 FC',
  };
  static const Map<String, int> planDays = {'day': 1, 'week': 7, 'month': 30};

  Future<void> decide(BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> req, bool approve) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final db = FirebaseFirestore.instance;
      final data = req.data();
      final batch = db.batch();
      if (approve) {
        final userRef = db.collection('users').doc(data['uid'].toString());
        final userSnap = await userRef.get();
        DateTime start = DateTime.now();
        final cur = userSnap.data()?['premiumUntil'];
        if (cur is Timestamp && cur.toDate().isAfter(start)) {
          start = cur.toDate();
        }
        final days = planDays[data['plan'].toString()] ?? 7;
        batch.update(userRef, {
          'premiumUntil': Timestamp.fromDate(start.add(Duration(days: days))),
        });
      }
      batch.update(req.reference, {
        'status': approve ? 'approved' : 'rejected',
        'decidedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      messenger.showSnackBar(SnackBar(
          content: Text(approve ? 'Abonnement validé.' : 'Demande refusée.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget requestCard(
      BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final plan = d['plan'].toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardBox(
        border: kLine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(planNames[plan] ?? plan,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                Text(planPrices[plan] ?? '',
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: kOrange)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Utilisateur : ${d['name'] ?? ''}',
                style: const TextStyle(fontSize: 13, color: kText2)),
            Text('Téléphone : ${d['phone'] ?? ''}',
                style: const TextStyle(fontSize: 13, color: kText2)),
            Text('ID : ${d['shortId'] ?? ''}',
                style: const TextStyle(fontSize: 13, color: kText2)),
            const SizedBox(height: 4),
            SelectableText('Code de validation : ${d['code'] ?? ''}',
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kAccent)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => decide(context, doc, false),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: kLine),
                        minimumSize: const Size.fromHeight(44)),
                    child: const Text('Refuser'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => decide(context, doc, true),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: kAccent,
                        foregroundColor: kBg,
                        minimumSize: const Size.fromHeight(44)),
                    child: const Text('Valider',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('requests')
          .where('status', isEqualTo: 'pending')
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
              child: Text('Impossible de charger les demandes.',
                  style: TextStyle(color: kRed)));
        }
        final qs = snap.data;
        if (qs == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (qs.docs.isEmpty) {
          return const Center(
              child: Text('Aucune demande en attente.',
                  style: TextStyle(color: kText2)));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final doc in qs.docs) requestCard(context, doc),
          ],
        );
      },
    );
  }
}

class AdminPublish extends StatefulWidget {
  const AdminPublish({super.key});

  @override
  State<AdminPublish> createState() => _AdminPublishState();
}

class _AdminPublishState extends State<AdminPublish> {
  bool premium = false;
  String method = 'text';
  final codeCtl = TextEditingController();
  final matchCtl = TextEditingController();
  final pickCtl = TextEditingController();
  final oddCtl = TextEditingController();
  final List<Map<String, String>> events = [];
  String? photoB64;
  bool busy = false;
  String? info;

  Map<String, String> currentEvent() => {
        'match': matchCtl.text.trim(),
        'pick': pickCtl.text.trim(),
        'odd': oddCtl.text.trim(),
      };

  void clearEventFields() {
    matchCtl.clear();
    pickCtl.clear();
    oddCtl.clear();
  }

  void addEvent() {
    if (matchCtl.text.trim().isEmpty) {
      setState(() => info = 'Entrez le match.');
      return;
    }
    setState(() {
      events.add(currentEvent());
      clearEventFields();
      info = null;
    });
  }

  Future<void> pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1000, imageQuality: 60);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        photoB64 = base64Encode(bytes);
        info = null;
      });
    } catch (e) {
      setState(() => info = 'Impossible de choisir la photo.');
    }
  }

  Future<void> publish() async {
    final Map<String, dynamic> payload;
    if (method == 'code') {
      if (codeCtl.text.trim().isEmpty) {
        setState(() => info = 'Entrez le code de réservation.');
        return;
      }
      payload = {'mode': 'code', 'code': codeCtl.text.trim()};
    } else if (method == 'photo') {
      if (photoB64 == null) {
        setState(() => info = 'Choisissez une photo.');
        return;
      }
      payload = {'mode': 'photo', 'photo': photoB64};
    } else {
      final list = [...events];
      if (matchCtl.text.trim().isNotEmpty) list.add(currentEvent());
      if (list.isEmpty) {
        setState(() => info = 'Ajoutez au moins un match.');
        return;
      }
      payload = {'mode': 'text', 'events': list};
    }
    setState(() {
      busy = true;
      info = null;
    });
    String result;
    try {
      await FirebaseFirestore.instance
          .collection(premium ? 'premiumCoupons' : 'freeCoupons')
          .add({...payload, 'createdAt': FieldValue.serverTimestamp()});
      codeCtl.clear();
      clearEventFields();
      events.clear();
      photoB64 = null;
      result = 'Coupon publié.';
    } catch (e) {
      result = friendlyError(e);
    }
    if (mounted) {
      setState(() {
        busy = false;
        info = result;
      });
    }
  }

  Widget methodContent() {
    if (method == 'code') {
      return Field(
          label: 'Code de réservation',
          hint: 'Entrez le code du coupon',
          controller: codeCtl);
    }
    if (method == 'photo') {
      return InkWell(
        onTap: pickPhoto,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kLine, width: 2),
          ),
          child: photoB64 == null
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_camera_outlined, color: kAccent, size: 32),
                    SizedBox(height: 8),
                    Text('Ajouter une photo du coupon',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    Text('Appuyez pour choisir une image',
                        style: TextStyle(fontSize: 13, color: kText2)),
                  ],
                )
              : Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(base64Decode(photoB64!),
                          fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 8),
                    const Text('Appuyez pour changer la photo',
                        style: TextStyle(fontSize: 13, color: kText2)),
                  ],
                ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in events)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardBox(
              child: Text(
                  '${e['match']}  ·  ${e['pick']}  ·  ${e['odd']}',
                  style: const TextStyle(fontSize: 13, color: kText2)),
            ),
          ),
        Field(
            label: 'Match', hint: 'Équipe A – Équipe B', controller: matchCtl),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: Field(
                    label: 'Pronostic', hint: 'Votre choix', controller: pickCtl)),
            const SizedBox(width: 10),
            Expanded(
                child: Field(
                    label: 'Cote',
                    hint: '0.00',
                    controller: oddCtl,
                    type: TextInputType.number)),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: addEvent,
          style: OutlinedButton.styleFrom(
              foregroundColor: kAccent,
              side: const BorderSide(color: kAccent),
              minimumSize: const Size.fromHeight(44)),
          child: const Text('Ajouter un autre match'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Que publier ?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
                child: segButton('Match gratuit', !premium,
                    () => setState(() => premium = false))),
            const SizedBox(width: 8),
            Expanded(
                child: segButton('Coupon Premium', premium,
                    () => setState(() => premium = true))),
          ],
        ),
        const SizedBox(height: 14),
        const Text('Comment publier ?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
                child: segButton('Code', method == 'code',
                    () => setState(() => method = 'code'))),
            const SizedBox(width: 8),
            Expanded(
                child: segButton('Photo', method == 'photo',
                    () => setState(() => method = 'photo'))),
            const SizedBox(width: 8),
            Expanded(
                child: segButton('Écrit', method == 'text',
                    () => setState(() => method = 'text'))),
          ],
        ),
        const SizedBox(height: 14),
        methodContent(),
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(info!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: kText2)),
          ),
        const SizedBox(height: 14),
        YellowButton(
            text: premium ? 'Publier le coupon Premium' : 'Publier le match gratuit',
            busy: busy,
            onPressed: publish),
      ],
    );
  }
}

class AdminUsers extends StatefulWidget {
  const AdminUsers({super.key});

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  String query = '';
  String filter = 'all';

  Widget tile(String label, int n, Color color) {
    return Expanded(
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
            color: kCard, borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, color: kText2)),
            Text('$n',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
              child: Text('Impossible de charger les utilisateurs.',
                  style: TextStyle(color: kRed)));
        }
        final qs = snap.data;
        if (qs == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final users = qs.docs.map((d) => Me(d.id, d.data())).toList();
        users.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        final premiumCount = users.where((u) => u.isPremium).length;
        final q = query.trim().toLowerCase();
        final shown = users.where((u) {
          if (filter == 'free' && u.isPremium) return false;
          if (filter == 'premium' && !u.isPremium) return false;
          if (q.isEmpty) return true;
          return u.name.toLowerCase().contains(q) || u.phone.contains(q);
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                tile('Total', users.length, Colors.white),
                const SizedBox(width: 8),
                tile('Gratuits', users.length - premiumCount, Colors.white),
                const SizedBox(width: 8),
                tile('Premium', premiumCount, kAccent),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: InputDecoration(
                hintText: 'Rechercher par nom ou numéro',
                hintStyle: const TextStyle(color: Color(0xFFC3CAE6)),
                filled: true,
                fillColor: kCard,
                prefixIcon: const Icon(Icons.search, color: kText2),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: kLine),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: kAccent, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                    child: segButton('Tous', filter == 'all',
                        () => setState(() => filter = 'all'))),
                const SizedBox(width: 8),
                Expanded(
                    child: segButton('Gratuits', filter == 'free',
                        () => setState(() => filter = 'free'))),
                const SizedBox(width: 8),
                Expanded(
                    child: segButton('Premium', filter == 'premium',
                        () => setState(() => filter = 'premium'))),
              ],
            ),
            const SizedBox(height: 12),
            for (final u in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                      color: kCard, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            Text(
                                u.isPremium && u.premiumUntil != null
                                    ? '${u.phone} · fin : ${fmtDate(u.premiumUntil!)}'
                                    : u.phone,
                                style: const TextStyle(
                                    fontSize: 13, color: kText2)),
                          ],
                        ),
                      ),
                      if (u.isPremium)
                        const Tag('PREMIUM', bg: kAccent, fg: kBg)
                      else
                        const Tag('GRATUIT', bg: kCard2, fg: Colors.white),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------- Notifications ----------

Future<void> syncNotifications(Me me) async {
  try {
    final fm = FirebaseMessaging.instance;
    await fm.requestPermission();
    final n = me.data['notif'];
    final Map<dynamic, dynamic> prefs = n is Map ? n : {};
    final freeOn = prefs['free'] != false;
    final premiumOn = prefs['premium'] != false && (me.isPremium || me.isAdmin);
    if (freeOn) {
      await fm.subscribeToTopic('free_coupon');
    } else {
      await fm.unsubscribeFromTopic('free_coupon');
    }
    if (premiumOn) {
      await fm.subscribeToTopic('premium_coupon');
    } else {
      await fm.unsubscribeFromTopic('premium_coupon');
    }
  } catch (_) {}
}

class NotificationsPage extends StatefulWidget {
  final Me me;
  const NotificationsPage({super.key, required this.me});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool freeOn = true;
  bool premiumOn = true;
  String? info;

  @override
  void initState() {
    super.initState();
    final n = widget.me.data['notif'];
    final Map<dynamic, dynamic> prefs = n is Map ? n : {};
    freeOn = prefs['free'] != false;
    premiumOn = prefs['premium'] != false;
  }

  Future<void> setPref(String key, bool value) async {
    setState(() {
      if (key == 'free') {
        freeOn = value;
      } else {
        premiumOn = value;
      }
      info = null;
    });
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.me.uid)
          .update({'notif.$key': value});
      final fm = FirebaseMessaging.instance;
      final topic = key == 'free' ? 'free_coupon' : 'premium_coupon';
      if (value) {
        await fm.requestPermission();
        await fm.subscribeToTopic(topic);
      } else {
        await fm.unsubscribeFromTopic(topic);
      }
    } catch (e) {
      if (mounted) setState(() => info = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBlue, title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
                color: kCard, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  value: freeOn,
                  activeColor: kAccent,
                  title: const Text('Coupon du jour',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Alerte à la publication du match gratuit.',
                      style: TextStyle(fontSize: 13, color: kText2)),
                  onChanged: (v) => setPref('free', v),
                ),
                const Divider(height: 1, color: kCard2),
                SwitchListTile(
                  value: premiumOn,
                  activeColor: kAccent,
                  title: const Text('Coupons Premium',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Alerte à chaque nouveau coupon Premium (abonnés seulement).',
                      style: TextStyle(fontSize: 13, color: kText2)),
                  onChanged: (v) => setPref('premium', v),
                ),
              ],
            ),
          ),
          if (info != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(info!, style: const TextStyle(color: kRed)),
            ),
          const SizedBox(height: 12),
          const Text(
            'Le statut de votre demande d’abonnement s’affiche dans l’onglet Abonnement.',
            style: TextStyle(fontSize: 13, color: kText2),
          ),
        ],
      ),
    );
  }
}

// ---------- Mise à jour automatique ----------

Future<void> checkUpdate(BuildContext context) async {
  try {
    final snap =
        await FirebaseFirestore.instance.collection('config').doc('app').get();
    final d = snap.data();
    if (d == null) return;
    final latest = (d['latestVersion'] as num?)?.toInt() ?? 0;
    final info = await PackageInfo.fromPlatform();
    final current = int.tryParse(info.buildNumber) ?? 0;
    if (latest <= current) return;
    if (!context.mounted) return;
    final forced = d['forced'] == true;
    final url = (d['apkUrl'] ?? '').toString();
    final msg = (d['message'] ?? '').toString();
    await showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (ctx) => PopScope(
        canPop: !forced,
        child: AlertDialog(
          backgroundColor: kCard,
          title: const Text('Nouvelle version disponible'),
          content: Text(msg.isEmpty
              ? 'Une nouvelle version de l’application est disponible.'
              : msg),
          actions: [
            if (!forced)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Plus tard'),
              ),
            ElevatedButton(
              onPressed: () {
                if (url.isNotEmpty) openUrl(url);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: kAccent, foregroundColor: kBg),
              child: const Text('Mettre à jour',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  } catch (_) {}
}

class AdminUpdate extends StatefulWidget {
  const AdminUpdate({super.key});

  @override
  State<AdminUpdate> createState() => _AdminUpdateState();
}

class _AdminUpdateState extends State<AdminUpdate> {
  final version = TextEditingController();
  final link = TextEditingController();
  final message = TextEditingController();
  bool forced = false;
  bool busy = false;
  String installed = '';
  String? info;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      final snap = await FirebaseFirestore.instance
          .collection('config')
          .doc('app')
          .get();
      final d = snap.data();
      if (!mounted) return;
      setState(() {
        installed = '${pkg.version} (${pkg.buildNumber})';
        if (d != null) {
          version.text = (d['latestVersion'] ?? '').toString();
          link.text = (d['apkUrl'] ?? '').toString();
          message.text = (d['message'] ?? '').toString();
          forced = d['forced'] == true;
        }
      });
    } catch (_) {}
  }

  Future<void> save() async {
    final v = int.tryParse(version.text.trim());
    if (v == null) {
      setState(() => info = 'Entrez le numéro de version (un nombre).');
      return;
    }
    if (link.text.trim().isEmpty) {
      setState(() => info = 'Entrez le lien de téléchargement.');
      return;
    }
    setState(() {
      busy = true;
      info = null;
    });
    String result;
    try {
      await FirebaseFirestore.instance.collection('config').doc('app').set({
        'latestVersion': v,
        'apkUrl': link.text.trim(),
        'message': message.text.trim(),
        'forced': forced,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      result = 'Mise à jour publiée. Vos clients la verront à leur prochaine ouverture.';
    } catch (e) {
      result = friendlyError(e);
    }
    if (mounted) {
      setState(() {
        busy = false;
        info = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CardBox(
          child: Text(
            'Version installée sur ce téléphone : $installed\n\nLe numéro de version est le nombre après le + dans le fichier pubspec.yaml (par exemple 1.1.0+2 : numéro 2). Les clients ayant un numéro plus petit verront le message de mise à jour.',
            style: const TextStyle(fontSize: 13, color: kText2),
          ),
        ),
        const SizedBox(height: 14),
        Field(
            label: 'Numéro de la dernière version',
            hint: 'Exemple : 3',
            controller: version,
            type: TextInputType.number),
        const SizedBox(height: 12),
        Field(
            label: 'Lien de téléchargement',
            hint: 'Lien Google Drive de l’APK',
            controller: link,
            type: TextInputType.url),
        const SizedBox(height: 12),
        Field(
            label: 'Message (facultatif)',
            hint: 'Ce qui change dans cette version',
            controller: message),
        const SizedBox(height: 8),
        SwitchListTile(
          value: forced,
          activeColor: kAccent,
          contentPadding: EdgeInsets.zero,
          title: const Text('Mise à jour obligatoire',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          subtitle: const Text('Le client ne peut pas fermer le message.',
              style: TextStyle(fontSize: 13, color: kText2)),
          onChanged: (v) => setState(() => forced = v),
        ),
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(info!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: kText2)),
          ),
        YellowButton(text: 'Publier la mise à jour', busy: busy, onPressed: save),
      ],
    );
  }
}

// ---------- Suppression des coupons ----------

class AdminCoupons extends StatelessWidget {
  const AdminCoupons({super.key});

  String describe(Map<String, dynamic> d) {
    final mode = d['mode'];
    if (mode == 'code') return 'Code : ${d['code'] ?? ''}';
    if (mode == 'photo') return 'Photo du coupon';
    final events = (d['events'] as List<dynamic>?) ?? [];
    if (events.isEmpty) return 'Coupon';
    final first = events.first;
    final name = first is Map ? (first['match'] ?? '').toString() : '';
    return events.length > 1 ? '$name (+${events.length - 1})' : name;
  }

  Future<bool> confirm(BuildContext context, String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Confirmer'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer', style: TextStyle(color: kRed)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> deleteOne(BuildContext context,
      DocumentReference<Map<String, dynamic>> ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final yes = await confirm(context, 'Supprimer ce coupon ?');
    if (!yes) return;
    try {
      await ref.delete();
      messenger.showSnackBar(const SnackBar(content: Text('Coupon supprimé.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> deleteAll(BuildContext context, String collection) async {
    final messenger = ScaffoldMessenger.of(context);
    final yes = await confirm(context, 'Supprimer tous les coupons de cette liste ?');
    if (!yes) return;
    try {
      final db = FirebaseFirestore.instance;
      final qs = await db.collection(collection).limit(400).get();
      final batch = db.batch();
      for (final d in qs.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      messenger.showSnackBar(
          SnackBar(content: Text('${qs.docs.length} coupon(s) supprimé(s).')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget couponRow(
      BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final t = d['createdAt'];
    final date = t is Timestamp ? fmtDate(t.toDate()) : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.only(left: 14, top: 6, bottom: 6, right: 4),
        decoration: BoxDecoration(
            color: kCard, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(describe(d),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(date,
                      style: const TextStyle(fontSize: 13, color: kText2)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline, color: kRed),
              onPressed: () => deleteOne(context, doc.reference),
            ),
          ],
        ),
      ),
    );
  }

  Widget section(BuildContext context, String title, String collection) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snap) {
        final qs = snap.data;
        final children = <Widget>[
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: kOrange)),
              ),
              if (qs != null && qs.docs.isNotEmpty)
                TextButton(
                  onPressed: () => deleteAll(context, collection),
                  child: const Text('Tout supprimer',
                      style: TextStyle(color: kRed)),
                ),
            ],
          ),
        ];
        if (snap.hasError) {
          children.add(const Text('Impossible de charger les coupons.',
              style: TextStyle(color: kRed)));
        } else if (qs == null) {
          children.add(const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: CircularProgressIndicator()),
          ));
        } else if (qs.docs.isEmpty) {
          children.add(
              const Text('Aucun coupon.', style: TextStyle(color: kText2)));
        } else {
          for (final doc in qs.docs) {
            children.add(couponRow(context, doc));
          }
        }
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        section(context, 'Match gratuit', 'freeCoupons'),
        const SizedBox(height: 20),
        section(context, 'Coupon Premium', 'premiumCoupons'),
      ],
    );
  }
}

// ---------- Bouton de la barre du haut ----------

String premiumLabel(Me me) {
  final until = me.premiumUntil;
  if (until == null) return 'Premium';
  final hours = until.difference(DateTime.now()).inHours;
  final days = (hours / 24).ceil();
  if (days <= 1) return 'Premium · 1 jour';
  return 'Premium · $days jours';
}

class HeaderPill extends StatelessWidget {
  final String text;
  final bool filled;
  final VoidCallback onTap;
  const HeaderPill(
      {super.key,
      required this.text,
      required this.filled,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = filled ? kBg : kAccent;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: filled ? kAccent : kCard2,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.workspace_premium, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(text,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Annonces ----------

Future<bool> askConfirm(BuildContext context, String text) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('Confirmer'),
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Supprimer', style: TextStyle(color: kRed)),
        ),
      ],
    ),
  );
  return ok == true;
}

class AnnouncementCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool big;
  final bool recruit;
  const AnnouncementCard(
      {super.key, required this.data, this.big = false, this.recruit = false});

  Widget? photoWidget() {
    final b64 = (data['photo'] ?? '').toString();
    if (b64.isEmpty) return null;
    try {
      return Image.memory(
        base64Decode(b64),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (c, e, s) => const SizedBox.shrink(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (data['title'] ?? '').toString();
    final text = (data['text'] ?? '').toString();
    final url = (data['buttonUrl'] ?? '').toString();
    final label = (data['buttonText'] ?? '').toString();
    final photo = photoWidget();
    final body = Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (recruit)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.campaign_outlined, color: kAccent, size: 20),
                  SizedBox(width: 8),
                  Text('Recrutement',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: kAccent)),
                ],
              ),
            ),
          Text(title,
              maxLines: big ? 2 : null,
              overflow: big ? TextOverflow.ellipsis : null,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(text,
                  maxLines: big ? 3 : null,
                  overflow: big ? TextOverflow.ellipsis : null,
                  style: const TextStyle(fontSize: 13, color: kText2)),
            ),
          if (url.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: () => openUrl(url),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: kAccent, foregroundColor: kBg),
                  child: Text(label.isEmpty ? 'En savoir plus' : label,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
        ],
      ),
    );
    final Widget? photoBox = photo == null
        ? null
        : (big
            ? Expanded(child: photo)
            : AspectRatio(aspectRatio: 16 / 9, child: photo));
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: recruit ? kAccent : kLine),
      ),
      child: Column(
        mainAxisSize: big ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photoBox != null) photoBox,
          body,
        ],
      ),
    );
  }
}

class AnnouncementCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  const AnnouncementCarousel({super.key, required this.items});

  @override
  State<AnnouncementCarousel> createState() => _AnnouncementCarouselState();
}

class _AnnouncementCarouselState extends State<AnnouncementCarousel> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final hasPhoto =
        items.any((e) => (e['photo'] ?? '').toString().isNotEmpty);
    return Column(
      children: [
        SizedBox(
          height: hasPhoto ? 270 : 160,
          child: PageView.builder(
            itemCount: items.length,
            onPageChanged: (i) => setState(() => page = i),
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(right: items.length > 1 ? 8 : 0),
              child: AnnouncementCard(data: items[i], big: true),
            ),
          ),
        ),
        if (items.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == page ? kAccent : kCard2,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class AdminAnnouncements extends StatefulWidget {
  const AdminAnnouncements({super.key});

  @override
  State<AdminAnnouncements> createState() => _AdminAnnouncementsState();
}

class _AdminAnnouncementsState extends State<AdminAnnouncements> {
  static const Map<String, String> slotNames = {
    'top': 'En haut',
    'middle': 'Au milieu',
    'recruit': 'Recrutement',
  };
  String slot = 'top';
  final titleCtl = TextEditingController();
  final textCtl = TextEditingController();
  final btnTextCtl = TextEditingController();
  final btnUrlCtl = TextEditingController();
  String? photoB64;
  bool busy = false;
  String? info;

  void chooseSlot(String s) {
    setState(() {
      slot = s;
      if (s == 'recruit' && btnUrlCtl.text.trim().isEmpty) {
        btnTextCtl.text = 'Postuler sur WhatsApp';
        btnUrlCtl.text = 'https://wa.me/243810373610?s=t';
      }
    });
  }

  Future<void> pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 900, imageQuality: 55);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        photoB64 = base64Encode(bytes);
        info = null;
      });
    } catch (e) {
      setState(() => info = 'Impossible de choisir la photo.');
    }
  }

  Future<void> publish() async {
    if (titleCtl.text.trim().isEmpty) {
      setState(() => info = 'Entrez un titre.');
      return;
    }
    final data = <String, dynamic>{
      'slot': slot,
      'title': titleCtl.text.trim(),
      'text': textCtl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (photoB64 != null) data['photo'] = photoB64;
    if (btnUrlCtl.text.trim().isNotEmpty) {
      data['buttonUrl'] = btnUrlCtl.text.trim();
      data['buttonText'] = btnTextCtl.text.trim().isEmpty
          ? 'En savoir plus'
          : btnTextCtl.text.trim();
    }
    setState(() {
      busy = true;
      info = null;
    });
    String result;
    try {
      await FirebaseFirestore.instance.collection('announcements').add(data);
      titleCtl.clear();
      textCtl.clear();
      btnTextCtl.clear();
      btnUrlCtl.clear();
      photoB64 = null;
      result = 'Annonce publiée.';
    } catch (e) {
      result = friendlyError(e);
    }
    if (mounted) {
      setState(() {
        busy = false;
        info = result;
      });
    }
  }

  Future<void> remove(
      BuildContext context, DocumentReference<Map<String, dynamic>> ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final yes = await askConfirm(context, 'Supprimer cette annonce ?');
    if (!yes) return;
    try {
      await ref.delete();
      messenger.showSnackBar(const SnackBar(content: Text('Annonce supprimée.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Où afficher l’annonce ?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
                child: segButton('En haut', slot == 'top', () => chooseSlot('top'))),
            const SizedBox(width: 8),
            Expanded(
                child: segButton(
                    'Au milieu', slot == 'middle', () => chooseSlot('middle'))),
            const SizedBox(width: 8),
            Expanded(
                child: segButton(
                    'Recrutement', slot == 'recruit', () => chooseSlot('recruit'))),
          ],
        ),
        const SizedBox(height: 14),
        Field(label: 'Titre', hint: 'Exemple : Match favori du jour', controller: titleCtl),
        const SizedBox(height: 12),
        Field(
            label: 'Texte (facultatif)',
            hint: 'Votre message',
            controller: textCtl,
            maxLines: 4),
        const SizedBox(height: 12),
        InkWell(
          onTap: pickPhoto,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 100),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kLine, width: 2),
            ),
            child: photoB64 == null
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.photo_camera_outlined, color: kAccent, size: 28),
                      SizedBox(height: 6),
                      Text('Ajouter une photo (facultatif)',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                    ],
                  )
                : Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(base64Decode(photoB64!),
                            fit: BoxFit.contain, height: 160),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => setState(() => photoB64 = null),
                        child: const Text('Retirer la photo',
                            style: TextStyle(color: kRed)),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Field(
            label: 'Texte du bouton (facultatif)',
            hint: 'Exemple : Voir l’offre',
            controller: btnTextCtl),
        const SizedBox(height: 12),
        Field(
            label: 'Lien du bouton (facultatif)',
            hint: 'https://...',
            controller: btnUrlCtl,
            type: TextInputType.url),
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(info!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: kText2)),
          ),
        const SizedBox(height: 14),
        YellowButton(text: 'Publier l’annonce', busy: busy, onPressed: publish),
        const SizedBox(height: 24),
        const Text('Annonces publiées',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700, color: kOrange)),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('announcements')
              .orderBy('createdAt', descending: true)
              .limit(20)
              .snapshots(),
          builder: (context, snap) {
            final qs = snap.data;
            if (snap.hasError) {
              return const Text('Impossible de charger les annonces.',
                  style: TextStyle(color: kRed));
            }
            if (qs == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (qs.docs.isEmpty) {
              return const Text('Aucune annonce.',
                  style: TextStyle(color: kText2));
            }
            return Column(
              children: [
                for (final doc in qs.docs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.only(
                          left: 14, top: 6, bottom: 6, right: 4),
                      decoration: BoxDecoration(
                          color: kCard,
                          borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text((doc.data()['title'] ?? '').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    slotNames[doc.data()['slot']] ?? '',
                                    style: const TextStyle(
                                        fontSize: 13, color: kText2)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Supprimer',
                            icon: const Icon(Icons.delete_outline,
                                color: kRed),
                            onPressed: () => remove(context, doc.reference),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ---------- Démarrage ----------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyBnWEqEVFUxq76BrsdWST5CoGRW-gPLm2Q',
      appId: '1:217879107788:android:c4f42be3abead1f9c2ca69',
      messagingSenderId: '217879107788',
      projectId: 'coupon-winner-bet',
      storageBucket: 'coupon-winner-bet.firebasestorage.app',
    ),
  );
  runApp(const CouponApp());
}

class CouponApp extends StatelessWidget {
  const CouponApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Coupon Winner Bet',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
      ),
      home: const AuthGate(),
    );
  }
}
