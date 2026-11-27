import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gestão Financeira',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const TelaLogin(),
    );
  }
}

class Projeto {
  final String id;
  final String nome;
  final String vigencia;
  final String fonte;
  final String responsavel;
  final double orcamento;

  Projeto({
    required this.id,
    required this.nome,
    required this.vigencia,
    required this.fonte,
    required this.responsavel,
    required this.orcamento,
  });

  factory Projeto.fromJson(Map<String, dynamic> j) => Projeto(
        id: (j['id'] ?? '').toString(),
        nome: (j['nome'] ?? '').toString(),
        vigencia: (j['vigencia'] ?? '').toString(),
        fonte: (j['fonte'] ?? '').toString(),
        responsavel: (j['responsavel'] ?? '').toString(),
        orcamento: (j['orcamento'] as num? ?? 0).toDouble(),
      );
}

class Rubrica {
  final String id;
  final String nome;
  final double limite;

  Rubrica({required this.id, required this.nome, required this.limite});

  factory Rubrica.fromJson(Map<String, dynamic> j) => Rubrica(
        id: (j['id'] ?? '').toString(),
        nome: (j['nome'] ?? '').toString(),
        limite: (j['limite'] as num? ?? 0).toDouble(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Rubrica && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

class Lancamento {
  final String id;
  final String projetoId;
  final String tipo;
  final DateTime data;
  final String descricao;
  final String rubricaId;
  final String rubricaNome;
  final double quantidade;
  final double valorUnit;
  final double valorTotal;
  final String situacao;
  final String autor;

  Lancamento({
    required this.id,
    required this.projetoId,
    required this.tipo,
    required this.data,
    required this.descricao,
    required this.rubricaId,
    required this.rubricaNome,
    required this.quantidade,
    required this.valorUnit,
    required this.valorTotal,
    required this.situacao,
    required this.autor,
  });
}

class Dashboard {
  final double receita;
  final double despesa;
  final double saldo;
  final double orcamento;
  final double executado;
  final Map<String, double> porRubrica;
  final List<String> alertas;

  Dashboard({
    required this.receita,
    required this.despesa,
    required this.saldo,
    required this.orcamento,
    required this.executado,
    required this.porRubrica,
    required this.alertas,
  });
}

class Mock {
  static final projetos = [
    Projeto(
      id: '1',
      nome: 'Pesquisa em Solos',
      vigencia: '01/03/2024 a 28/02/2026',
      fonte: 'FAPERGS',
      responsavel: 'Coordenação',
      orcamento: 30000,
    ),
    Projeto(
      id: '2',
      nome: 'Água e Ambiente',
      vigencia: '01/01/2025 a 31/12/2026',
      fonte: 'CNPq',
      responsavel: 'Laboratório Ambiental',
      orcamento: 45000,
    ),
  ];

  static final rubricas = [
    Rubrica(id: '0', nome: 'Receita', limite: 0),
    Rubrica(id: '1', nome: 'Diárias', limite: 1600),
    Rubrica(id: '2', nome: 'Passagens', limite: 2000),
    Rubrica(id: '3', nome: 'Material de Consumo', limite: 1900),
    Rubrica(id: '4', nome: 'Serviços de Terceiros', limite: 1000),
    Rubrica(id: '5', nome: 'Material Permanente', limite: 23500),
  ];

  static final lancamentos = <Lancamento>[
    Lancamento(
      id: '1',
      projetoId: '1',
      tipo: 'RECEITA',
      data: DateTime(2025, 3, 1),
      descricao: 'Receita operacional',
      rubricaId: '0',
      rubricaNome: 'Receita',
      quantidade: 1,
      valorUnit: 559453.02,
      valorTotal: 559453.02,
      situacao: 'CONFIRMADO',
      autor: 'Sistema',
    ),
    Lancamento(
      id: '2',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 5),
      descricao: 'Diárias nacionais',
      rubricaId: '1',
      rubricaNome: 'Diárias',
      quantidade: 5,
      valorUnit: 320,
      valorTotal: 1600,
      situacao: 'CONFIRMADO',
      autor: 'Coordenador',
    ),
    Lancamento(
      id: '3',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 10),
      descricao: 'Passagens aéreas',
      rubricaId: '2',
      rubricaNome: 'Passagens',
      quantidade: 1,
      valorUnit: 1800,
      valorTotal: 1800,
      situacao: 'CONFIRMADO',
      autor: 'Gestor',
    ),
    Lancamento(
      id: '4',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 12),
      descricao: 'Notebook Dell',
      rubricaId: '5',
      rubricaNome: 'Material Permanente',
      quantidade: 1,
      valorUnit: 8500,
      valorTotal: 8500,
      situacao: 'PENDENTE',
      autor: 'Gestor',
    ),
  ];
}

class Api {
  static const baseUrl = 'https://sua-api.com/api';
  static const usarMock = true;

  static String? token;
  static String? usuario;
  static String? perfil;

  static Map<String, String> get headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<void> login(String email, String senha, String tipo) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 400));
      if (email.trim().isEmpty || senha.trim().isEmpty) {
        throw 'Preencha e-mail e senha.';
      }
      token = 'abc';
      usuario = email;
      perfil = tipo;
      return;
    }
    final r = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'senha': senha}),
    );
    if (r.statusCode != 200) throw 'Login falhou.';
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    token = j['token']?.toString();
    usuario = j['nome']?.toString() ?? email;
    perfil = j['perfil']?.toString() ?? tipo;
  }

  static Future<List<Projeto>> getProjetos() async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 300));
      return Mock.projetos;
    }
    final r = await http.get(Uri.parse('$baseUrl/projects'), headers: headers);
    if (r.statusCode != 200) throw 'Erro projetos';
    return (jsonDecode(r.body) as List)
        .map((e) => Projeto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<List<Rubrica>> getRubricas(String projetoId) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 200));
      return Mock.rubricas;
    }
    final r = await http.get(
      Uri.parse('$baseUrl/projects/$projetoId/rubricas'),
      headers: headers,
    );
    if (r.statusCode != 200) throw 'Erro rubricas';
    return (jsonDecode(r.body) as List)
        .map((e) => Rubrica.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<List<Lancamento>> getLancamentos(
    String projetoId, {
    String? rubricaId,
    String? situacao,
    DateTime? inicio,
    DateTime? fim,
  }) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 300));
      return Mock.lancamentos.where((l) {
        if (l.projetoId != projetoId) return false;
        if (rubricaId != null && l.rubricaId != rubricaId) return false;
        if (situacao != null && l.situacao != situacao) return false;
        if (inicio != null &&
            l.data.isBefore(DateTime(inicio.year, inicio.month, inicio.day))) {
          return false;
        }
        if (fim != null &&
            l.data.isAfter(DateTime(fim.year, fim.month, fim.day, 23, 59, 59))) {
          return false;
        }
        return true;
      }).toList();
    }
    final params = <String, String>{};
    if (rubricaId != null) params['rubricaId'] = rubricaId;
    if (situacao != null) params['situacao'] = situacao;
    if (inicio != null) params['inicio'] = inicio.toIso8601String();
    if (fim != null) params['fim'] = fim.toIso8601String();
    final uri = Uri.parse('$baseUrl/projects/$projetoId/transactions')
        .replace(queryParameters: params.isEmpty ? null : params);
    final r = await http.get(uri, headers: headers);
    if (r.statusCode != 200) throw 'Erro lançamentos';
    return (jsonDecode(r.body) as List).map((e) {
      final j = e as Map<String, dynamic>;
      return Lancamento(
        id: (j['id'] ?? '').toString(),
        projetoId: projetoId,
        tipo: (j['tipo'] ?? 'DESPESA').toString(),
        data: DateTime.tryParse((j['data'] ?? '').toString()) ?? DateTime.now(),
        descricao: (j['descricao'] ?? '').toString(),
        rubricaId: (j['rubricaId'] ?? '').toString(),
        rubricaNome: (j['rubricaNome'] ?? '').toString(),
        quantidade: (j['quantidade'] as num? ?? 0).toDouble(),
        valorUnit: (j['valorUnitario'] as num? ?? 0).toDouble(),
        valorTotal: (j['valorTotal'] as num? ?? 0).toDouble(),
        situacao: (j['situacao'] ?? 'PENDENTE').toString(),
        autor: (j['autor'] ?? '').toString(),
      );
    }).toList();
  }

  static Future<Lancamento> criarLancamento({
    required String projetoId,
    required String tipo,
    required DateTime data,
    required String descricao,
    required Rubrica rubrica,
    required double quantidade,
    required double valorUnit,
    required String situacao,
  }) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 400));
      final l = Lancamento(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        projetoId: projetoId,
        tipo: tipo,
        data: data,
        descricao: descricao,
        rubricaId: rubrica.id,
        rubricaNome: rubrica.nome,
        quantidade: quantidade,
        valorUnit: valorUnit,
        valorTotal: quantidade * valorUnit,
        situacao: situacao,
        autor: usuario ?? '',
      );
      Mock.lancamentos.add(l);
      return l;
    }
    final r = await http.post(
      Uri.parse('$baseUrl/projects/$projetoId/transactions'),
      headers: headers,
      body: jsonEncode({
        'tipo': tipo,
        'data': data.toIso8601String(),
        'descricao': descricao,
        'rubricaId': rubrica.id,
        'quantidade': quantidade,
        'valorUnitario': valorUnit,
        'situacao': situacao,
      }),
    );
    if (r.statusCode != 200 && r.statusCode != 201) throw 'Erro ao salvar';
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return Lancamento(
      id: (j['id'] ?? '').toString(),
      projetoId: projetoId,
      tipo: tipo,
      data: data,
      descricao: descricao,
      rubricaId: rubrica.id,
      rubricaNome: rubrica.nome,
      quantidade: quantidade,
      valorUnit: valorUnit,
      valorTotal: quantidade * valorUnit,
      situacao: situacao,
      autor: usuario ?? '',
    );
  }

  static Future<void> enviarAnexo(
      String lancamentoId, Uint8List bytes, String nome) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 300));
      return;
    }
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/transactions/$lancamentoId/attachments'),
    );
    if (token != null) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: nome));
    final res = await req.send();
    if (res.statusCode >= 300) throw 'Erro anexo';
  }

  static Future<Dashboard> getDashboard(String projetoId) async {
    if (usarMock) {
      await Future.delayed(const Duration(milliseconds: 300));
      final p = Mock.projetos.firstWhere((e) => e.id == projetoId);
      final lista = Mock.lancamentos.where((l) => l.projetoId == projetoId);
      final receita = lista
          .where((l) => l.tipo == 'RECEITA')
          .fold<double>(0, (s, l) => s + l.valorTotal);
      final despesa = lista
          .where((l) => l.tipo == 'DESPESA')
          .fold<double>(0, (s, l) => s + l.valorTotal);
      final mapa = <String, double>{};
      for (final l in lista.where((l) => l.tipo == 'DESPESA')) {
        mapa[l.rubricaNome] = (mapa[l.rubricaNome] ?? 0) + l.valorTotal;
      }
      final alertas = <String>[];
      for (final rb in Mock.rubricas) {
        if (rb.limite <= 0) continue;
        final gasto = lista
            .where((l) => l.tipo == 'DESPESA' && l.rubricaId == rb.id)
            .fold<double>(0, (s, l) => s + l.valorTotal);
        if (gasto > rb.limite) {
          alertas.add('${rb.nome}: estourou o limite.');
        } else if (gasto >= rb.limite * 0.8) {
          alertas.add('${rb.nome}: perto do limite.');
        }
      }
      return Dashboard(
        receita: receita,
        despesa: despesa,
        saldo: receita - despesa,
        orcamento: p.orcamento,
        executado: despesa,
        porRubrica: mapa,
        alertas: alertas,
      );
    }
    final r = await http.get(
      Uri.parse('$baseUrl/projects/$projetoId/dashboard'),
      headers: headers,
    );
    if (r.statusCode != 200) throw 'Erro dashboard';
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final mapa = <String, double>{};
    (j['porRubrica'] as Map?)?.forEach((k, v) {
      mapa[k.toString()] = (v as num? ?? 0).toDouble();
    });
    return Dashboard(
      receita: (j['receitaTotal'] as num? ?? 0).toDouble(),
      despesa: (j['despesaTotal'] as num? ?? 0).toDouble(),
      saldo: (j['saldoDisponivel'] as num? ?? 0).toDouble(),
      orcamento: (j['orcamentoPrevisto'] as num? ?? 0).toDouble(),
      executado: (j['executado'] as num? ?? 0).toDouble(),
      porRubrica: mapa,
      alertas: (j['alertas'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class TelaLogin extends StatefulWidget {
  const TelaLogin({super.key});

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  final email = TextEditingController();
  final senha = TextEditingController();
  String perfil = 'coordenador';
  bool carregando = false;

  @override
  void dispose() {
    email.dispose();
    senha.dispose();
    super.dispose();
  }

  Future<void> entrar() async {
    setState(() => carregando = true);
    try {
      await Api.login(email.text, senha.text, perfil);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const TelaProjetos()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gestão Financeira')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                const Icon(Icons.account_balance_wallet, size: 72),
                const SizedBox(height: 24),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: senha,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Senha',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: perfil,
                  decoration: const InputDecoration(
                    labelText: 'Perfil',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'coordenador', child: Text('Coordenador')),
                    DropdownMenuItem(value: 'gestor', child: Text('Gestor')),
                    DropdownMenuItem(
                        value: 'consulta', child: Text('Consulta')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => perfil = v);
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: carregando ? null : entrar,
                    child: carregando
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Entrar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TelaProjetos extends StatefulWidget {
  const TelaProjetos({super.key});

  @override
  State<TelaProjetos> createState() => _TelaProjetosState();
}

class _TelaProjetosState extends State<TelaProjetos> {
  late Future<List<Projeto>> fut;
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    fut = Api.getProjetos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Projetos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Api.token = null;
              Api.usuario = null;
              Api.perfil = null;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const TelaLogin()),
                (r) => false,
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Projeto>>(
        future: fut,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('Erro ao carregar'));
          }
          final lista = snap.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: lista.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final p = lista[i];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.science)),
                  title: Text(p.nome),
                  subtitle: Text(
                      '${p.vigencia}\n${p.fonte} • ${p.responsavel}\nOrçamento: ${fmt.format(p.orcamento)}'),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TelaDashboard(projeto: p),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class TelaDashboard extends StatefulWidget {
  final Projeto projeto;
  const TelaDashboard({super.key, required this.projeto});

  @override
  State<TelaDashboard> createState() => _TelaDashboardState();
}

class _TelaDashboardState extends State<TelaDashboard> {
  int refresh = 0;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.projeto.nome),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Resumo'),
              Tab(text: 'Lançamentos'),
              Tab(text: 'Relatório'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            AbaResumo(
              key: ValueKey('resumo_$refresh'),
              projeto: widget.projeto,
            ),
            AbaLancamentos(
              projeto: widget.projeto,
              aoMudar: () => setState(() => refresh++),
            ),
            AbaRelatorio(projeto: widget.projeto),
          ],
        ),
      ),
    );
  }
}

class AbaResumo extends StatefulWidget {
  final Projeto projeto;
  const AbaResumo({super.key, required this.projeto});

  @override
  State<AbaResumo> createState() => _AbaResumoState();
}

class _AbaResumoState extends State<AbaResumo> {
  late Future<Dashboard> fut;
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    fut = Api.getDashboard(widget.projeto.id);
  }

  Widget card(String titulo, String valor, IconData icone, Color cor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icone, color: cor),
            Text(titulo, style: const TextStyle(fontSize: 12)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valor,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Dashboard>(
      future: fut,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return const Center(child: Text('Erro'));
        }
        final d = snap.data!;
        final cores = [
          Colors.blue,
          Colors.green,
          Colors.orange,
          Colors.purple,
          Colors.red,
          Colors.teal,
        ];

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.35,
              children: [
                card('Receita', fmt.format(d.receita), Icons.arrow_downward,
                    Colors.green),
                card('Despesa', fmt.format(d.despesa), Icons.arrow_upward,
                    Colors.red),
                card('Saldo', fmt.format(d.saldo), Icons.account_balance_wallet,
                    Colors.blue),
                card('Executado', fmt.format(d.executado), Icons.pie_chart,
                    Colors.orange),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Previsto x Executado',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: d.orcamento <= 0
                          ? 0.0
                          : (d.executado / d.orcamento)
                              .clamp(0.0, 1.0)
                              .toDouble(),
                    ),
                    const SizedBox(height: 8),
                    Text('Previsto: ${fmt.format(d.orcamento)}'),
                    Text('Executado: ${fmt.format(d.executado)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Despesas por rubrica',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (d.porRubrica.isEmpty)
                      const Text('Sem despesas.')
                    else
                      SizedBox(
                        height: 230,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 30,
                            sections: d.porRubrica.entries
                                .toList()
                                .asMap()
                                .entries
                                .map((e) {
                              final i = e.key;
                              final item = e.value;
                              return PieChartSectionData(
                                value: item.value,
                                title: item.key,
                                color: cores[i % cores.length],
                                radius: 70,
                                titleStyle: const TextStyle(
                                  fontSize: 9,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Alertas',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (d.alertas.isEmpty)
                      const Text('Nenhum alerta.')
                    else
                      ...d.alertas.map((a) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading:
                                const Icon(Icons.warning, color: Colors.orange),
                            title: Text(a),
                          )),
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

class AbaLancamentos extends StatefulWidget {
  final Projeto projeto;
  final VoidCallback aoMudar;

  const AbaLancamentos({
    super.key,
    required this.projeto,
    required this.aoMudar,
  });

  @override
  State<AbaLancamentos> createState() => _AbaLancamentosState();
}

class _AbaLancamentosState extends State<AbaLancamentos> {
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final df = DateFormat('dd/MM/yyyy');

  List<Rubrica> rubricas = [];
  List<Lancamento> lista = [];
  bool carregando = true;
  String rubricaSel = 'Todas';
  String situacaoSel = 'Todas';
  DateTime? inicio;
  DateTime? fim;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try {
      final rbs = await Api.getRubricas(widget.projeto.id);
      final ls = await Api.getLancamentos(
        widget.projeto.id,
        rubricaId: rubricaSel == 'Todas' ? null : rubricaSel,
        situacao: situacaoSel == 'Todas' ? null : situacaoSel,
        inicio: inicio,
        fim: fim,
      );
      if (!mounted) return;
      setState(() {
        rubricas = rbs;
        lista = ls;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erro ao carregar')),
      );
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  Future<void> escolherData(bool ehInicio) async {
    final p = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (p == null) return;
    setState(() {
      if (ehInicio) {
        inicio = p;
      } else {
        fim = p;
      }
    });
    carregar();
  }

  Future<void> novo() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaNovoLancamento(projeto: widget.projeto),
      ),
    );
    if (ok == true) {
      carregar();
      widget.aoMudar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    value: rubricaSel,
                    decoration: const InputDecoration(
                      labelText: 'Rubrica',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                          value: 'Todas', child: Text('Todas')),
                      ...rubricas.map((r) =>
                          DropdownMenuItem(value: r.id, child: Text(r.nome))),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => rubricaSel = v);
                      carregar();
                    },
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    value: situacaoSel,
                    decoration: const InputDecoration(
                      labelText: 'Situação',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas')),
                      DropdownMenuItem(
                          value: 'PENDENTE', child: Text('Pendente')),
                      DropdownMenuItem(
                          value: 'CONFIRMADO', child: Text('Confirmado')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => situacaoSel = v);
                      carregar();
                    },
                  ),
                ),
                OutlinedButton(
                  onPressed: () => escolherData(true),
                  child: Text(inicio == null ? 'De' : df.format(inicio!)),
                ),
                OutlinedButton(
                  onPressed: () => escolherData(false),
                  child: Text(fim == null ? 'Até' : df.format(fim!)),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      inicio = null;
                      fim = null;
                      rubricaSel = 'Todas';
                      situacaoSel = 'Todas';
                    });
                    carregar();
                  },
                  icon: const Icon(Icons.filter_alt_off),
                ),
              ],
            ),
          ),
          if (carregando)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: carregar,
                child: lista.isEmpty
                    ? ListView(children: const [
                        SizedBox(height: 100),
                        Center(child: Text('Nenhum lançamento.')),
                      ])
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: lista.length,
                        itemBuilder: (_, i) {
                          final l = lista[i];
                          final ehRec = l.tipo == 'RECEITA';
                          return Card(
                            child: ListTile(
                              leading: Icon(
                                ehRec
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: ehRec ? Colors.green : Colors.red,
                              ),
                              title: Text(l.descricao),
                              subtitle: Text(
                                  '${df.format(l.data)} • ${l.rubricaNome}\n${l.situacao} • ${l.autor}'),
                              isThreeLine: true,
                              trailing: Text(
                                fmt.format(l.valorTotal),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: ehRec ? Colors.green : Colors.red,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
        ],
      ),
      floatingActionButton: Api.perfil == 'consulta'
          ? null
          : FloatingActionButton(
              onPressed: novo,
              child: const Icon(Icons.add),
            ),
    );
  }
}

class TelaNovoLancamento extends StatefulWidget {
  final Projeto projeto;
  const TelaNovoLancamento({super.key, required this.projeto});

  @override
  State<TelaNovoLancamento> createState() => _TelaNovoLancamentoState();
}

class _TelaNovoLancamentoState extends State<TelaNovoLancamento> {
  final formKey = GlobalKey<FormState>();
  final descricao = TextEditingController();
  final qtd = TextEditingController(text: '1');
  final valor = TextEditingController();

  late Future<List<Rubrica>> futRubricas;
  String tipo = 'DESPESA';
  String situacao = 'PENDENTE';
  DateTime data = DateTime.now();
  Rubrica? rubrica;
  XFile? anexo;
  bool salvando = false;

  @override
  void initState() {
    super.initState();
    futRubricas = Api.getRubricas(widget.projeto.id);
  }

  @override
  void dispose() {
    descricao.dispose();
    qtd.dispose();
    valor.dispose();
    super.dispose();
  }

  double parse(String s) {
    final limpo = s.trim();
    if (limpo.contains(',')) {
      return double.tryParse(limpo.replaceAll('.', '').replaceAll(',', '.')) ??
          0;
    }
    return double.tryParse(limpo) ?? 0;
  }

  Future<void> escolherAnexo() async {
    final p = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (p == null) return;
    setState(() => anexo = p);
  }

  Future<void> salvar() async {
    if (!formKey.currentState!.validate()) return;
    if (rubrica == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a rubrica')),
      );
      return;
    }
    final confirma = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar'),
        content: const Text('Deseja salvar este lançamento?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (confirma != true) return;

    setState(() => salvando = true);
    try {
      final l = await Api.criarLancamento(
        projetoId: widget.projeto.id,
        tipo: tipo,
        data: data,
        descricao: descricao.text.trim(),
        rubrica: rubrica!,
        quantidade: parse(qtd.text),
        valorUnit: parse(valor.text),
        situacao: situacao,
      );
      if (anexo != null) {
        final bytes = await anexo!.readAsBytes();
        await Api.enviarAnexo(l.id, bytes, anexo!.name);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erro ao salvar')),
      );
    } finally {
      if (mounted) setState(() => salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Novo Lançamento')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              value: tipo,
              decoration: const InputDecoration(
                labelText: 'Tipo',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'RECEITA', child: Text('Receita')),
                DropdownMenuItem(value: 'DESPESA', child: Text('Despesa')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => tipo = v);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(df.format(data)),
              onPressed: () async {
                final p = await showDatePicker(
                  context: context,
                  initialDate: data,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (p != null) setState(() => data = p);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: descricao,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe a descrição' : null,
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Rubrica>>(
              future: futRubricas,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                final lista = snap.data ?? [];
                return DropdownButtonFormField<Rubrica>(
                  value: rubrica,
                  decoration: const InputDecoration(
                    labelText: 'Rubrica',
                    border: OutlineInputBorder(),
                  ),
                  items: lista
                      .map((r) =>
                          DropdownMenuItem(value: r, child: Text(r.nome)))
                      .toList(),
                  onChanged: (v) => setState(() => rubrica = v),
                  validator: (v) => v == null ? 'Selecione' : null,
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: qtd,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Quantidade',
                border: OutlineInputBorder(),
              ),
              validator: (v) => parse(v ?? '') <= 0 ? 'Inválido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: valor,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Valor unitário',
                border: OutlineInputBorder(),
              ),
              validator: (v) => parse(v ?? '') <= 0 ? 'Inválido' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: situacao,
              decoration: const InputDecoration(
                labelText: 'Situação',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'PENDENTE', child: Text('Pendente')),
                DropdownMenuItem(
                    value: 'CONFIRMADO', child: Text('Confirmado')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => situacao = v);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: escolherAnexo,
              icon: const Icon(Icons.attach_file),
              label: Text(anexo == null ? 'Anexar comprovante' : anexo!.name),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: salvando ? null : salvar,
                child: salvando
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Salvar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AbaRelatorio extends StatefulWidget {
  final Projeto projeto;
  const AbaRelatorio({super.key, required this.projeto});

  @override
  State<AbaRelatorio> createState() => _AbaRelatorioState();
}

class _AbaRelatorioState extends State<AbaRelatorio> {
  bool gerando = false;

  Future<void> gerar() async {
    setState(() => gerando = true);
    try {
      final d = await Api.getDashboard(widget.projeto.id);
      final ls = await Api.getLancamentos(widget.projeto.id);
      final money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
      final df = DateFormat('dd/MM/yyyy');

      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Header(level: 0, child: pw.Text('Relatório Financeiro')),
            pw.Text(widget.projeto.nome),
            pw.SizedBox(height: 6),
            pw.Text('Vigência: ${widget.projeto.vigencia}'),
            pw.Text('Fonte: ${widget.projeto.fonte}'),
            pw.Text('Responsável: ${widget.projeto.responsavel}'),
            pw.SizedBox(height: 14),
            pw.Text('Resumo',
                style:
                    pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Indicador', 'Valor'],
              data: [
                ['Receita', money.format(d.receita)],
                ['Despesa', money.format(d.despesa)],
                ['Saldo', money.format(d.saldo)],
                ['Orçamento', money.format(d.orcamento)],
                ['Executado', money.format(d.executado)],
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Text('Por rubrica',
                style:
                    pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Rubrica', 'Valor'],
              data: d.porRubrica.entries
                  .map((e) => [e.key, money.format(e.value)])
                  .toList(),
            ),
            pw.SizedBox(height: 14),
            pw.Text('Lançamentos',
                style:
                    pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Data', 'Tipo', 'Descrição', 'Rubrica', 'Valor'],
              data: ls
                  .map((l) => [
                        df.format(l.data),
                        l.tipo,
                        l.descricao,
                        l.rubricaNome,
                        money.format(l.valorTotal),
                      ])
                  .toList(),
            ),
            if (d.alertas.isNotEmpty) ...[
              pw.SizedBox(height: 14),
              pw.Text('Alertas',
                  style: pw.TextStyle(
                      fontSize: 14, fontWeight: pw.FontWeight.bold)),
              ...d.alertas.map((a) => pw.Text('- $a')),
            ],
          ],
        ),
      );

      final bytes = await doc.save();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'relatorio_${widget.projeto.id}.pdf',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erro ao gerar PDF')),
      );
    } finally {
      if (mounted) setState(() => gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.picture_as_pdf, size: 72),
            const SizedBox(height: 16),
            const Text(
              'Gera um PDF com resumo, despesas por rubrica e lançamentos.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: gerando ? null : gerar,
                icon: gerando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download),
                label: Text(gerando ? 'Gerando...' : 'Gerar PDF'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}