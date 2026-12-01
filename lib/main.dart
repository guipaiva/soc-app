import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/lista_incidentes_screen.dart';
import 'screens/login_page.dart';

const papeisValidos = {'analista', 'operador', 'admin'};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MeuApp());
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Central de Incidentes',
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// Troca de tela sozinha quando alguém entra ou sai.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Carregando();
        }
        final user = snap.data;
        if (user == null) return const LoginPage();

        // A key com o uid faz o PapelGate ser recriado (e ler o papel de novo)
        // só quando muda o usuário logado, nunca em rebuilds comuns.
        return PapelGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

/// Lê o papel em usuarios/{uid} uma única vez por login.
class PapelGate extends StatefulWidget {
  const PapelGate({super.key, required this.uid});

  final String uid;

  @override
  State<PapelGate> createState() => _PapelGateState();
}

class _PapelGateState extends State<PapelGate> {
  late Future<String?> _papel;

  @override
  void initState() {
    super.initState();
    _papel = _lerPapel();
  }

  Future<String?> _lerPapel() async {
    final doc = await FirebaseFirestore.instance
        .collection('usuarios')
        .doc(widget.uid)
        .get();
    final papel = doc.data()?['papel'];
    return (papel is String && papeisValidos.contains(papel)) ? papel : null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _papel,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _Carregando();
        }
        if (snap.hasError) {
          return _Aviso(
            mensagem: 'Não foi possível carregar sua conta.',
            onTentarDeNovo: () => setState(() => _papel = _lerPapel()),
          );
        }
        final papel = snap.data;
        if (papel == null) {
          return const _Aviso(
            mensagem: 'Conta sem papel. Peça acesso a um administrador.',
          );
        }
        return ListaIncidentesScreen(papel: papel);
      },
    );
  }
}

class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.mensagem, this.onTentarDeNovo});

  final String mensagem;
  final VoidCallback? onTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  mensagem,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 24),
                if (onTentarDeNovo != null) ...[
                  OutlinedButton(
                    onPressed: onTentarDeNovo,
                    child: const Text('Tentar de novo'),
                  ),
                  const SizedBox(height: 8),
                ],
                // O AuthGate percebe o signOut e volta pro login sozinho.
                FilledButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('Sair'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}