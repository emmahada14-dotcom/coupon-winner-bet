import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

String emailFromPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  return '$digits@couponwinnerbet.app';
}

String fmtDate(DateTime d) {
  final day = d.day.toString().padLeft(2, '0');
  final month = d.month.toString().padLeft(2, '0');
  return '$day/$month/${d.year}';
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
  const Field({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.obscure = false,
    this.type,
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
        return Scaffold(
          appBar: AppBar(
            backgroundColor: kBlue,
            toolbarHeight: 64,
            title: const Icon(Icons.confirmation_number_outlined,
                color: kAccent, size: 36),
          ),
          body: IndexedStack(
            index: index,
            children: [
              HomePage(me: me, onSubscribe: () => setState(() => index = 1)),
              SubscribePage(me: me),
              ProfilePage(me: me),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: index,
            onTap: (i) => setState(() => index = i),
            type: BottomNavigationBarType.fixed,
            backgroundColor: kBlue,
            selectedItemColor: kAccent,
            unselectedItemColor: Colors.white,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined), label: 'Accueil'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.star_border), label: 'Abonnement'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline), label: 'Profil'),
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
                    Text((m['pick'] ?? '').toString(),
                        style: const TextStyle(fontSize: 13, color: kText2)),
                  ],
                ),
              ),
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
          .limit(1)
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
        return CouponView(data: qs.docs.first.data());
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
        premiumBlock,
        const SizedBox(height: 16),
        const Text(
          'Jeu réservé aux 18 ans et plus. Jouez avec modération.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFFC3CAE6)),
        ),
      ],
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
                    const Text('Votre ID',
                        style: TextStyle(fontSize: 12, color: kText2)),
                    Text(me.shortId,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: kAccent)),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: me.shortId)),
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
              Text('1. Donnez votre ID à un vendeur agréé.',
                  style: TextStyle(fontSize: 13, color: kText2)),
              Text('2. Faites votre versement chez le vendeur.',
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
              infoRow('Mon ID', me.shortId, color: kAccent),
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
