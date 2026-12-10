// ignore_for_file: deprecated_member_use
// ignore_for_file: prefer_const_constructors

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart' hide XFile;

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Gestão Financeira de Projetos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
        useMaterial3: true,
        cardTheme: CardThemeData(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const TelaLogin(),
    );
  }
}

class ApiException implements Exception {
  final String mensagem;
  ApiException(this.mensagem);

  @override
  String toString() => mensagem;
}

class Projeto {
  final String id;
  final String nome;
  final String vigencia;
  final String fonte;
  final String responsavel;
  final double orcamento;

  DateTime? get inicioVigencia => _dataDaVigencia(0);
  DateTime? get fimVigencia => _dataDaVigencia(1);

  DateTime? _dataDaVigencia(int posicao) {
    final achados =
        RegExp(r'(\d{2})/(\d{2})/(\d{4})').allMatches(vigencia).toList();
    if (achados.length <= posicao) return null;
    final m = achados[posicao];
    return DateTime(
      int.parse(m.group(3)!),
      int.parse(m.group(2)!),
      int.parse(m.group(1)!),
    );
  }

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

class Subrubrica {
  final String id;
  final String rubricaId;
  final String nome;
  final double valorUnitario;
  final double quantidade;

  Subrubrica({
    required this.id,
    required this.rubricaId,
    required this.nome,
    required this.valorUnitario,
    required this.quantidade,
  });

  double get valorTotal => valorUnitario * quantidade;

  factory Subrubrica.fromJson(Map<String, dynamic> j, String rubricaId) =>
      Subrubrica(
        id: (j['id'] ?? '').toString(),
        rubricaId: (j['rubricaId'] ?? rubricaId).toString(),
        nome: (j['nome'] ?? '').toString(),
        valorUnitario: (j['valorUnitario'] as num? ?? 0).toDouble(),
        quantidade: (j['quantidade'] as num? ?? 1).toDouble(),
      );
}

class Rubrica {
  final String id;
  final String nome;
  final double limite;
  final double alertaPercentual;
  final List<Subrubrica> subrubricas;

  Rubrica({
    required this.id,
    required this.nome,
    required this.limite,
    this.alertaPercentual = 80,
    List<Subrubrica>? subrubricas,
  }) : subrubricas = subrubricas ?? [];

  double get subtotalItens =>
      subrubricas.fold<double>(0, (s, item) => s + item.valorTotal);

  double get limiteEfetivo => limite > 0 ? limite : subtotalItens;

  factory Rubrica.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] ?? '').toString();
    final subs = (j['subrubricas'] as List? ?? [])
        .map((e) => Subrubrica.fromJson(e as Map<String, dynamic>, id))
        .toList();
    return Rubrica(
      id: id,
      nome: (j['nome'] ?? '').toString(),
      limite: (j['limite'] as num? ?? 0).toDouble(),
      alertaPercentual: (j['alertaPercentual'] as num? ?? 80).toDouble(),
      subrubricas: subs,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Rubrica && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

class HistoricoMovimentacao {
  final DateTime data;
  final String autor;
  final String acao;

  HistoricoMovimentacao({
    required this.data,
    required this.autor,
    required this.acao,
  });

  factory HistoricoMovimentacao.fromJson(Map<String, dynamic> j) =>
      HistoricoMovimentacao(
        data: DateTime.tryParse((j['data'] ?? '').toString()) ?? DateTime.now(),
        autor: (j['autor'] ?? '').toString(),
        acao: (j['acao'] ?? '').toString(),
      );
}

class AnexoInfo {
  final String id;
  final String nome;
  final String? url;
  final Uint8List? bytes;

  AnexoInfo({
    required this.id,
    required this.nome,
    this.url,
    this.bytes,
  });

  bool get ehImagem {
    final n = nome.toLowerCase();
    return n.endsWith('.jpg') || n.endsWith('.jpeg') || n.endsWith('.png');
  }

  factory AnexoInfo.fromJson(Map<String, dynamic> j) => AnexoInfo(
        id: (j['id'] ?? '').toString(),
        nome: (j['nome'] ?? j['filename'] ?? 'comprovante').toString(),
        url: j['url']?.toString(),
      );
}

class Lancamento {
  final String id;
  final String projetoId;
  final String tipo;
  final DateTime data;
  final String descricao;
  final String rubricaId;
  final String rubricaNome;
  final String? subrubricaNome;
  final double quantidade;
  final double valorUnit;
  final double valorTotal;
  final String situacao;
  final String autor;
  final DateTime criadoEm;
  final List<AnexoInfo> anexos;
  final List<HistoricoMovimentacao> historico;

  Lancamento({
    required this.id,
    required this.projetoId,
    required this.tipo,
    required this.data,
    required this.descricao,
    required this.rubricaId,
    required this.rubricaNome,
    this.subrubricaNome,
    required this.quantidade,
    required this.valorUnit,
    required this.valorTotal,
    required this.situacao,
    required this.autor,
    required this.criadoEm,
    List<AnexoInfo>? anexos,
    List<HistoricoMovimentacao>? historico,
  })  : anexos = anexos ?? [],
        historico = historico ?? [];

  factory Lancamento.fromJson(Map<String, dynamic> j, String projetoId) =>
      Lancamento(
        id: (j['id'] ?? '').toString(),
        projetoId: (j['projetoId'] ?? projetoId).toString(),
        tipo: (j['tipo'] ?? 'DESPESA').toString().toUpperCase(),
        data: DateTime.tryParse((j['data'] ?? '').toString()) ?? DateTime.now(),
        descricao: (j['descricao'] ?? '').toString(),
        rubricaId: (j['rubricaId'] ?? '').toString(),
        rubricaNome: (j['rubricaNome'] ?? '').toString(),
        subrubricaNome: j['subrubricaNome']?.toString(),
        quantidade: (j['quantidade'] as num? ?? 0).toDouble(),
        valorUnit: (j['valorUnitario'] as num? ?? 0).toDouble(),
        valorTotal: (j['valorTotal'] as num? ?? 0).toDouble(),
        situacao: (j['situacao'] ?? 'PENDENTE').toString().toUpperCase(),
        autor: (j['autor'] ?? '').toString(),
        criadoEm: DateTime.tryParse((j['criadoEm'] ?? j['data'] ?? '').toString()) ??
            DateTime.now(),
        anexos: (j['anexos'] as List? ?? [])
            .map((e) => AnexoInfo.fromJson(e as Map<String, dynamic>))
            .toList(),
        historico: (j['historico'] as List? ?? [])
            .map((e) =>
                HistoricoMovimentacao.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ArquivoAnexo {
  final String nome;
  final Uint8List bytes;

  ArquivoAnexo({required this.nome, required this.bytes});
}

const int tamanhoMaximoAnexo = 5 * 1024 * 1024;

void _validarTamanho(Uint8List bytes) {
  if (bytes.length > tamanhoMaximoAnexo) {
    throw ApiException('O arquivo excede o limite de 5 MB.');
  }
}

Future<ArquivoAnexo?> selecionarFoto(ImageSource origem) async {
  final p = await ImagePicker().pickImage(source: origem, imageQuality: 70);
  if (p == null) return null;
  final bytes = await p.readAsBytes();
  _validarTamanho(bytes);
  return ArquivoAnexo(nome: p.name, bytes: bytes);
}

Future<ArquivoAnexo?> selecionarArquivo() async {
  final r = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    withData: true,
  );
  if (r == null || r.files.isEmpty) return null;
  final f = r.files.first;
  final bytes = f.bytes;
  if (bytes == null) {
    throw ApiException('Não foi possível ler o arquivo selecionado.');
  }
  _validarTamanho(bytes);
  return ArquivoAnexo(nome: f.name, bytes: bytes);
}

class AlertaOrcamento {
  final String titulo;
  final String mensagem;
  final bool critico;

  AlertaOrcamento({
    required this.titulo,
    required this.mensagem,
    required this.critico,
  });

  factory AlertaOrcamento.fromDynamic(dynamic item) {
    if (item is Map<String, dynamic>) {
      return AlertaOrcamento(
        titulo: (item['titulo'] ?? 'Alerta').toString(),
        mensagem: (item['mensagem'] ?? '').toString(),
        critico: item['critico'] == true ||
            (item['nivel']?.toString().toUpperCase() == 'CRITICO'),
      );
    }
    final texto = item.toString();
    final ehCritico = texto.toLowerCase().contains('estourou') ||
        texto.toLowerCase().contains('insuficiente') ||
        texto.toLowerCase().contains('excedido');
    return AlertaOrcamento(
      titulo: ehCritico ? 'Saldo insuficiente' : 'Atenção ao limite',
      mensagem: texto,
      critico: ehCritico,
    );
  }
}

class Dashboard {
  final double receita;
  final double despesa;
  final double saldo;
  final double orcamento;
  final double executado;
  final Map<String, double> porRubrica;
  final List<AlertaOrcamento> alertas;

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
  static final projetos = <Projeto>[
    Projeto(
      id: '1',
      nome: 'Projeto de Pesquisa Científica',
      vigencia: '01/03/2024 a 28/02/2026',
      fonte: 'FAPERGS',
      responsavel: 'Coordenação Geral',
      orcamento: 559453.02,
    ),
    Projeto(
      id: '2',
      nome: 'Pesquisa em Solos',
      vigencia: '01/01/2025 a 31/12/2026',
      fonte: 'CNPq',
      responsavel: 'Laboratório Ambiental',
      orcamento: 30000.00,
    ),
  ];

  static final Map<String, List<Rubrica>> rubricasPorProjeto = {
    '1': _rubricasPadrao(),
    '2': _rubricasPadrao(),
  };

  static List<Rubrica> _rubricasPadrao() => [
        Rubrica(id: '0', nome: 'Receita', limite: 0),
        Rubrica(
          id: '1',
          nome: 'Diárias',
          limite: 1600,
          subrubricas: [
            Subrubrica(
              id: 's1',
              rubricaId: '1',
              nome: 'Diárias Nacionais',
              valorUnitario: 320,
              quantidade: 5,
            ),
          ],
        ),
        Rubrica(
          id: '2',
          nome: 'Passagens',
          limite: 2000,
          subrubricas: [
            Subrubrica(
              id: 's2',
              rubricaId: '2',
              nome: 'Santa Cruz do Sul - Porto Alegre (rodoviário - ida/volta)',
              valorUnitario: 200,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's3',
              rubricaId: '2',
              nome: 'Porto Alegre - Brasília (aéreo - ida/volta)',
              valorUnitario: 1800,
              quantidade: 1,
            ),
          ],
        ),
        Rubrica(
          id: '3',
          nome: 'Material de Consumo',
          limite: 1900,
          subrubricas: [
            Subrubrica(
              id: 's4',
              rubricaId: '3',
              nome: 'Mouse Magic Apple',
              valorUnitario: 1000,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's5',
              rubricaId: '3',
              nome: 'Teclado sem fio Logitech compatível Apple',
              valorUnitario: 250,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's6',
              rubricaId: '3',
              nome: 'Kit teclado e mouse sem fio DELL ou Logitech',
              valorUnitario: 250,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's7',
              rubricaId: '3',
              nome: 'Adaptador USB-C/USB',
              valorUnitario: 100,
              quantidade: 2,
            ),
            Subrubrica(
              id: 's8',
              rubricaId: '3',
              nome: 'Cabo Adaptador USB-C/VGA',
              valorUnitario: 100,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's9',
              rubricaId: '3',
              nome: 'Cabo Adaptador USB-C/HDMI',
              valorUnitario: 100,
              quantidade: 1,
            ),
          ],
        ),
        Rubrica(
          id: '4',
          nome: 'Serviços de Terceiros',
          limite: 1000,
          subrubricas: [
            Subrubrica(
              id: 's10',
              rubricaId: '4',
              nome: 'Material de divulgação do seminário',
              valorUnitario: 500,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's11',
              rubricaId: '4',
              nome: 'Revisão/tradução de artigos para publicação',
              valorUnitario: 500,
              quantidade: 1,
            ),
          ],
        ),
        Rubrica(
          id: '5',
          nome: 'Material Permanente',
          limite: 23500,
          subrubricas: [
            Subrubrica(
              id: 's12',
              rubricaId: '5',
              nome: 'Notebook Apple MacBook Pro 13" M2',
              valorUnitario: 14000,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's13',
              rubricaId: '5',
              nome: 'Notebook Dell Intel-Core i7 16GB RAM 14 polegadas',
              valorUnitario: 8500,
              quantidade: 1,
            ),
            Subrubrica(
              id: 's14',
              rubricaId: '5',
              nome: 'Monitor para microcomputador de 23.8 ou 24 polegadas',
              valorUnitario: 1000,
              quantidade: 1,
            ),
          ],
        ),
      ];

  static final lancamentos = <Lancamento>[
    Lancamento(
      id: '1',
      projetoId: '1',
      tipo: 'RECEITA',
      data: DateTime(2025, 3, 1),
      descricao: 'Repasse de recursos aprovados',
      rubricaId: '0',
      rubricaNome: 'Receita',
      quantidade: 1,
      valorUnit: 559453.02,
      valorTotal: 559453.02,
      situacao: 'CONFIRMADO',
      autor: 'Sistema',
      criadoEm: DateTime(2025, 3, 1, 9, 0),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 3, 1, 9, 0),
          autor: 'Sistema',
          acao: 'Lançamento de receita criado e confirmado',
        ),
      ],
    ),
    Lancamento(
      id: '2',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 5),
      descricao: 'Revisão e divulgação de artigos',
      rubricaId: '4',
      rubricaNome: 'Serviços de Terceiros',
      subrubricaNome: 'Revisão/tradução de artigos para publicação',
      quantidade: 1,
      valorUnit: 989.83,
      valorTotal: 989.83,
      situacao: 'CONFIRMADO',
      autor: 'Coordenador',
      criadoEm: DateTime(2025, 3, 5, 14, 20),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 3, 5, 14, 20),
          autor: 'Coordenador',
          acao: 'Despesa registrada e confirmada',
        ),
      ],
    ),
    Lancamento(
      id: '3',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 10),
      descricao: 'Equipamentos e infraestrutura de pesquisa',
      rubricaId: '5',
      rubricaNome: 'Material Permanente',
      subrubricaNome: 'Notebook Apple MacBook Pro 13" M2',
      quantidade: 1,
      valorUnit: 89089.00,
      valorTotal: 89089.00,
      situacao: 'CONFIRMADO',
      autor: 'Gestor',
      criadoEm: DateTime(2025, 3, 10, 11, 15),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 3, 10, 11, 15),
          autor: 'Gestor',
          acao: 'Despesa registrada no sistema',
        ),
      ],
    ),
    Lancamento(
      id: '4',
      projetoId: '1',
      tipo: 'DESPESA',
      data: DateTime(2025, 3, 15),
      descricao: 'Diárias e passagens da equipe',
      rubricaId: '2',
      rubricaNome: 'Passagens',
      subrubricaNome: 'Porto Alegre - Brasília (aéreo - ida/volta)',
      quantidade: 1,
      valorUnit: 6000.00,
      valorTotal: 6000.00,
      situacao: 'PENDENTE',
      autor: 'Gestor',
      criadoEm: DateTime(2025, 3, 15, 16, 40),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 3, 15, 16, 40),
          autor: 'Gestor',
          acao: 'Lançamento pendente de confirmação',
        ),
      ],
    ),
    Lancamento(
      id: '5',
      projetoId: '2',
      tipo: 'RECEITA',
      data: DateTime(2025, 2, 1),
      descricao: 'Liberação orçamento CNPq',
      rubricaId: '0',
      rubricaNome: 'Receita',
      quantidade: 1,
      valorUnit: 30000.00,
      valorTotal: 30000.00,
      situacao: 'CONFIRMADO',
      autor: 'Sistema',
      criadoEm: DateTime(2025, 2, 1, 10, 0),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 2, 1, 10, 0),
          autor: 'Sistema',
          acao: 'Crédito orçamentário registrado',
        ),
      ],
    ),
    Lancamento(
      id: '6',
      projetoId: '2',
      tipo: 'DESPESA',
      data: DateTime(2025, 2, 10),
      descricao: 'Diárias Nacionais',
      rubricaId: '1',
      rubricaNome: 'Diárias',
      subrubricaNome: 'Diárias Nacionais',
      quantidade: 5,
      valorUnit: 320.00,
      valorTotal: 1600.00,
      situacao: 'CONFIRMADO',
      autor: 'Coordenador',
      criadoEm: DateTime(2025, 2, 10, 13, 0),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 2, 10, 13, 0),
          autor: 'Coordenador',
          acao: 'Diárias lançadas',
        ),
      ],
    ),
    Lancamento(
      id: '7',
      projetoId: '2',
      tipo: 'DESPESA',
      data: DateTime(2025, 2, 14),
      descricao: 'Porto Alegre - Brasília (aéreo - ida/volta)',
      rubricaId: '2',
      rubricaNome: 'Passagens',
      subrubricaNome: 'Porto Alegre - Brasília (aéreo - ida/volta)',
      quantidade: 1,
      valorUnit: 1800.00,
      valorTotal: 1800.00,
      situacao: 'CONFIRMADO',
      autor: 'Gestor',
      criadoEm: DateTime(2025, 2, 14, 15, 30),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 2, 14, 15, 30),
          autor: 'Gestor',
          acao: 'Passagem registrada',
        ),
      ],
    ),
    Lancamento(
      id: '8',
      projetoId: '2',
      tipo: 'DESPESA',
      data: DateTime(2025, 2, 20),
      descricao: 'Notebook Dell Intel-Core i7 16GB RAM 14 polegadas',
      rubricaId: '5',
      rubricaNome: 'Material Permanente',
      subrubricaNome: 'Notebook Dell Intel-Core i7 16GB RAM 14 polegadas',
      quantidade: 1,
      valorUnit: 8500.00,
      valorTotal: 8500.00,
      situacao: 'PENDENTE',
      autor: 'Gestor',
      criadoEm: DateTime(2025, 2, 20, 17, 10),
      historico: [
        HistoricoMovimentacao(
          data: DateTime(2025, 2, 20, 17, 10),
          autor: 'Gestor',
          acao: 'Aquisição pendente de confirmação',
        ),
      ],
    ),
  ];
}

class Api {
  static String baseUrl = 'https://sua-api.com/api';
  static bool usarApiReal = false;
  static const Duration timeoutPadrao = Duration(seconds: 12);

  static String? token;
  static String? usuario;
  static String? perfil;

  static bool get podeEditar =>
      perfil == 'coordenador' || perfil == 'gestor';

  static bool get podeCriarProjeto => perfil == 'coordenador';

  static Map<String, String> get headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static String get _urlLimpa =>
      baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  static Future<T> _executar<T>(Future<T> Function() chamada) async {
    try {
      return await chamada().timeout(timeoutPadrao);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
          'Tempo de resposta esgotado. Verifique sua conexão com a internet.');
    } on SocketException {
      throw ApiException(
          'Sem conexão com a internet. Verifique a rede e tente novamente.');
    } on http.ClientException {
      throw ApiException(
          'Servidor indisponível ou sem conexão de rede. Tente novamente.');
    } catch (e) {
      throw ApiException('Erro de comunicação com a API: $e');
    }
  }

  static void encerrarSessao() {
    token = null;
    usuario = null;
    perfil = null;
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const TelaLogin()),
      (rota) => false,
    );
  }

  static void _validarStatus(http.Response r, String contexto) {
    if (r.statusCode >= 200 && r.statusCode < 300) return;
    if (r.statusCode == 401) {
      if (token != null) {
        encerrarSessao();
        throw ApiException('Sessão expirada. Faça login novamente.');
      }
      throw ApiException('E-mail ou senha inválidos.');
    }
    if (r.statusCode == 403) {
      throw ApiException(
          'Acesso negado para o perfil atual (403).');
    }
    if (r.statusCode == 404) {
      throw ApiException('Recurso não encontrado em $contexto (404).');
    }
    String detalhe = '';
    try {
      final j = jsonDecode(r.body);
      if (j is Map && (j['message'] != null || j['erro'] != null)) {
        detalhe = ' - ${j['message'] ?? j['erro']}';
      }
    } catch (_) {}
    throw ApiException('Falha em $contexto (HTTP ${r.statusCode})$detalhe.');
  }

  static Future<void> login(String email, String senha, String tipo) async {
    if (email.trim().isEmpty || senha.trim().isEmpty) {
      throw ApiException('Preencha e-mail e senha.');
    }
    if (usarApiReal && !_urlLimpa.toLowerCase().startsWith('https://')) {
      throw ApiException('A URL da API deve usar HTTPS.');
    }
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 350));
      token = 'jwt_demo_${DateTime.now().millisecondsSinceEpoch}';
      usuario = email.trim();
      perfil = tipo;
      return;
    }
    await _executar(() async {
      final r = await http.post(
        Uri.parse('$_urlLimpa/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email.trim(),
          'senha': senha,
          'perfil': tipo,
        }),
      );
      _validarStatus(r, 'autenticação');
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final jwt = (j['token'] ?? j['accessToken'] ?? '').toString();
      if (jwt.isEmpty) {
        throw ApiException('A API não retornou um token JWT válido.');
      }
      token = jwt;
      usuario = (j['nome'] ?? j['email'] ?? email).toString();
      perfil = (j['perfil'] ?? tipo).toString().toLowerCase();
    });
  }

  static Future<List<Projeto>> getProjetos() async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      return List<Projeto>.from(Mock.projetos);
    }
    return _executar(() async {
      final r = await http.get(
        Uri.parse('$_urlLimpa/projects'),
        headers: headers,
      );
      _validarStatus(r, 'projetos');
      final body = jsonDecode(r.body);
      final lista = body is List ? body : (body['data'] as List? ?? []);
      return lista
          .map((e) => Projeto.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  static Future<Projeto> criarProjeto({
    required String nome,
    required String vigencia,
    required String fonte,
    required String responsavel,
    required double orcamento,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 300));
      final novo = Projeto(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: nome,
        vigencia: vigencia,
        fonte: fonte,
        responsavel: responsavel,
        orcamento: orcamento,
      );
      Mock.projetos.add(novo);
      Mock.rubricasPorProjeto[novo.id] = [
        Rubrica(id: '0', nome: 'Receita', limite: 0),
        Rubrica(id: '1', nome: 'Diárias', limite: 0),
        Rubrica(id: '2', nome: 'Passagens', limite: 0),
        Rubrica(id: '3', nome: 'Material de Consumo', limite: 0),
        Rubrica(id: '4', nome: 'Serviços de Terceiros', limite: 0),
        Rubrica(id: '5', nome: 'Material Permanente', limite: 0),
      ];
      return novo;
    }
    return _executar(() async {
      final r = await http.post(
        Uri.parse('$_urlLimpa/projects'),
        headers: headers,
        body: jsonEncode({
          'nome': nome,
          'vigencia': vigencia,
          'fonte': fonte,
          'responsavel': responsavel,
          'orcamento': orcamento,
        }),
      );
      _validarStatus(r, 'cadastro de projeto');
      return Projeto.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
    });
  }

  static Future<List<Rubrica>> getRubricas(String projetoId) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 200));
      return List<Rubrica>.from(
        Mock.rubricasPorProjeto[projetoId] ?? Mock._rubricasPadrao(),
      );
    }
    return _executar(() async {
      final r = await http.get(
        Uri.parse('$_urlLimpa/projects/$projetoId/rubricas'),
        headers: headers,
      );
      _validarStatus(r, 'rubricas');
      final body = jsonDecode(r.body);
      final lista = body is List ? body : (body['data'] as List? ?? []);
      return lista
          .map((e) => Rubrica.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  static Future<Rubrica> criarRubrica({
    required String projetoId,
    required String nome,
    required double limite,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      final rb = Rubrica(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: nome,
        limite: limite,
      );
      final lista = Mock.rubricasPorProjeto.putIfAbsent(
        projetoId,
        () => Mock._rubricasPadrao(),
      );
      lista.add(rb);
      return rb;
    }
    return _executar(() async {
      final r = await http.post(
        Uri.parse('$_urlLimpa/projects/$projetoId/rubricas'),
        headers: headers,
        body: jsonEncode({'nome': nome, 'limite': limite}),
      );
      _validarStatus(r, 'cadastro de rubrica');
      return Rubrica.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
    });
  }

  static Future<Subrubrica> criarSubrubrica({
    required String projetoId,
    required String rubricaId,
    required String nome,
    required double valorUnitario,
    required double quantidade,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      final sub = Subrubrica(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rubricaId: rubricaId,
        nome: nome,
        valorUnitario: valorUnitario,
        quantidade: quantidade,
      );
      final lista = Mock.rubricasPorProjeto[projetoId] ?? [];
      final idx = lista.indexWhere((r) => r.id == rubricaId);
      if (idx != -1) {
        lista[idx].subrubricas.add(sub);
      }
      return sub;
    }
    return _executar(() async {
      final r = await http.post(
        Uri.parse(
            '$_urlLimpa/projects/$projetoId/rubricas/$rubricaId/subrubricas'),
        headers: headers,
        body: jsonEncode({
          'nome': nome,
          'valorUnitario': valorUnitario,
          'quantidade': quantidade,
        }),
      );
      _validarStatus(r, 'cadastro de subrubrica');
      return Subrubrica.fromJson(
        jsonDecode(r.body) as Map<String, dynamic>,
        rubricaId,
      );
    });
  }

  static Future<List<Lancamento>> getLancamentos(
    String projetoId, {
    String? rubricaId,
    String? situacao,
    String? tipo,
    String? busca,
    DateTime? inicio,
    DateTime? fim,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      final termo = busca?.trim().toLowerCase() ?? '';
      return Mock.lancamentos.where((l) {
        if (l.projetoId != projetoId) return false;
        if (rubricaId != null && l.rubricaId != rubricaId) return false;
        if (situacao != null && l.situacao != situacao) return false;
        if (tipo != null && l.tipo != tipo) return false;
        if (termo.isNotEmpty &&
            !l.descricao.toLowerCase().contains(termo) &&
            !l.rubricaNome.toLowerCase().contains(termo)) {
          return false;
        }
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
    return _executar(() async {
      final params = <String, String>{};
      if (rubricaId != null) params['rubricaId'] = rubricaId;
      if (situacao != null) params['situacao'] = situacao;
      if (tipo != null) params['tipo'] = tipo;
      if (busca != null && busca.trim().isNotEmpty) {
        params['busca'] = busca.trim();
      }
      if (inicio != null) params['inicio'] = inicio.toIso8601String();
      if (fim != null) params['fim'] = fim.toIso8601String();
      final uri = Uri.parse('$_urlLimpa/projects/$projetoId/transactions')
          .replace(queryParameters: params.isEmpty ? null : params);
      final r = await http.get(uri, headers: headers);
      _validarStatus(r, 'lançamentos');
      final body = jsonDecode(r.body);
      final lista = body is List ? body : (body['data'] as List? ?? []);
      return lista
          .map((e) => Lancamento.fromJson(e as Map<String, dynamic>, projetoId))
          .toList();
    });
  }

  static Future<Lancamento> criarLancamento({
    required String projetoId,
    required String tipo,
    required DateTime data,
    required String descricao,
    required Rubrica rubrica,
    String? subrubricaNome,
    required double quantidade,
    required double valorUnit,
    required String situacao,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 300));
      final agora = DateTime.now();
      final autorAtual = usuario ?? 'Usuário';
      final l = Lancamento(
        id: agora.millisecondsSinceEpoch.toString(),
        projetoId: projetoId,
        tipo: tipo,
        data: data,
        descricao: descricao,
        rubricaId: rubrica.id,
        rubricaNome: rubrica.nome,
        subrubricaNome: subrubricaNome,
        quantidade: quantidade,
        valorUnit: valorUnit,
        valorTotal: quantidade * valorUnit,
        situacao: situacao,
        autor: autorAtual,
        criadoEm: agora,
        historico: [
          HistoricoMovimentacao(
            data: agora,
            autor: autorAtual,
            acao: 'Lançamento criado ($situacao)',
          ),
        ],
      );
      Mock.lancamentos.add(l);
      return l;
    }
    return _executar(() async {
      final r = await http.post(
        Uri.parse('$_urlLimpa/projects/$projetoId/transactions'),
        headers: headers,
        body: jsonEncode({
          'tipo': tipo,
          'data': data.toIso8601String(),
          'descricao': descricao,
          'rubricaId': rubrica.id,
          if (subrubricaNome != null) 'subrubricaNome': subrubricaNome,
          'quantidade': quantidade,
          'valorUnitario': valorUnit,
          'valorTotal': quantidade * valorUnit,
          'situacao': situacao,
        }),
      );
      _validarStatus(r, 'criação de lançamento');
      return Lancamento.fromJson(
        jsonDecode(r.body) as Map<String, dynamic>,
        projetoId,
      );
    });
  }

  static Future<Lancamento> atualizarLancamento({
    required Lancamento original,
    required String tipo,
    required DateTime data,
    required String descricao,
    required Rubrica rubrica,
    String? subrubricaNome,
    required double quantidade,
    required double valorUnit,
    required String situacao,
  }) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 300));
      final agora = DateTime.now();
      final autorAtual = usuario ?? 'Usuário';
      final novoHistorico = List<HistoricoMovimentacao>.from(original.historico)
        ..add(
          HistoricoMovimentacao(
            data: agora,
            autor: autorAtual,
            acao: 'Alterado para $situacao (${NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(quantidade * valorUnit)})',
          ),
        );
      final atualizado = Lancamento(
        id: original.id,
        projetoId: original.projetoId,
        tipo: tipo,
        data: data,
        descricao: descricao,
        rubricaId: rubrica.id,
        rubricaNome: rubrica.nome,
        subrubricaNome: subrubricaNome,
        quantidade: quantidade,
        valorUnit: valorUnit,
        valorTotal: quantidade * valorUnit,
        situacao: situacao,
        autor: original.autor,
        criadoEm: original.criadoEm,
        anexos: List<AnexoInfo>.from(original.anexos),
        historico: novoHistorico,
      );
      final idx = Mock.lancamentos.indexWhere((e) => e.id == original.id);
      if (idx != -1) Mock.lancamentos[idx] = atualizado;
      return atualizado;
    }
    return _executar(() async {
      final r = await http.put(
        Uri.parse(
            '$_urlLimpa/projects/${original.projetoId}/transactions/${original.id}'),
        headers: headers,
        body: jsonEncode({
          'tipo': tipo,
          'data': data.toIso8601String(),
          'descricao': descricao,
          'rubricaId': rubrica.id,
          if (subrubricaNome != null) 'subrubricaNome': subrubricaNome,
          'quantidade': quantidade,
          'valorUnitario': valorUnit,
          'valorTotal': quantidade * valorUnit,
          'situacao': situacao,
        }),
      );
      _validarStatus(r, 'atualização de lançamento');
      return Lancamento.fromJson(
        jsonDecode(r.body) as Map<String, dynamic>,
        original.projetoId,
      );
    });
  }

  static Future<AnexoInfo> enviarAnexo(
    String lancamentoId,
    Uint8List bytes,
    String nome,
  ) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      final info = AnexoInfo(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: nome,
        bytes: bytes,
      );
      final idx = Mock.lancamentos.indexWhere((l) => l.id == lancamentoId);
      if (idx != -1) {
        Mock.lancamentos[idx].anexos.add(info);
        Mock.lancamentos[idx].historico.add(
              HistoricoMovimentacao(
                data: DateTime.now(),
                autor: usuario ?? 'Usuário',
                acao: 'Comprovante anexado: $nome',
              ),
            );
      }
      return info;
    }
    return _executar(() async {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('$_urlLimpa/transactions/$lancamentoId/attachments'),
      );
      if (token != null) {
        req.headers['Authorization'] = 'Bearer $token';
      }
      req.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: nome),
      );
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      _validarStatus(res, 'envio de comprovante');
      if (res.body.isNotEmpty) {
        return AnexoInfo.fromJson(
            jsonDecode(res.body) as Map<String, dynamic>);
      }
      return AnexoInfo(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: nome,
      );
    });
  }

  static Future<Dashboard> getDashboard(String projetoId) async {
    if (!usarApiReal) {
      await Future.delayed(const Duration(milliseconds: 250));
      final p = Mock.projetos.firstWhere((e) => e.id == projetoId);
      final lista = Mock.lancamentos.where(
          (l) => l.projetoId == projetoId && l.situacao != 'CANCELADO');
      final rubricas =
          Mock.rubricasPorProjeto[projetoId] ?? Mock._rubricasPadrao();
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
      final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
      final alertas = <AlertaOrcamento>[];
      for (final rb in rubricas) {
        final limiteEf = rb.limiteEfetivo;
        if (limiteEf <= 0) continue;
        final gasto = lista
            .where((l) => l.tipo == 'DESPESA' && l.rubricaId == rb.id)
            .fold<double>(0, (s, l) => s + l.valorTotal);
        if (gasto > limiteEf) {
          alertas.add(
            AlertaOrcamento(
              titulo: '${rb.nome}: limite excedido',
              mensagem:
                  'Executado ${fmt.format(gasto)} de ${fmt.format(limiteEf)} (saldo insuficiente).',
              critico: true,
            ),
          );
        } else if (gasto >= limiteEf * (rb.alertaPercentual / 100)) {
          final pct = ((gasto / limiteEf) * 100).toStringAsFixed(0);
          alertas.add(
            AlertaOrcamento(
              titulo: '${rb.nome}: próxima do limite',
              mensagem:
                  '$pct% utilizado (${fmt.format(gasto)} de ${fmt.format(limiteEf)}).',
              critico: false,
            ),
          );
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
    return _executar(() async {
      final r = await http.get(
        Uri.parse('$_urlLimpa/projects/$projetoId/dashboard'),
        headers: headers,
      );
      _validarStatus(r, 'dashboard');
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
        alertas: (j['alertas'] as List? ?? [])
            .map(AlertaOrcamento.fromDynamic)
            .toList(),
      );
    });
  }

  static Future<Uint8List?> baixarRelatorioPdfApi(String projetoId) async {
    if (!usarApiReal) return null;
    try {
      final r = await http
          .get(
            Uri.parse('$_urlLimpa/projects/$projetoId/reports/pdf'),
            headers: {
              if (token != null) 'Authorization': 'Bearer $token',
              'Accept': 'application/pdf',
            },
          )
          .timeout(timeoutPadrao);
      if (r.statusCode == 200 && r.bodyBytes.isNotEmpty) {
        return r.bodyBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> baixarRelatorioCsvApi(String projetoId) async {
    if (!usarApiReal) return null;
    try {
      final r = await http
          .get(
            Uri.parse('$_urlLimpa/projects/$projetoId/reports/csv'),
            headers: {
              if (token != null) 'Authorization': 'Bearer $token',
              'Accept': 'text/csv',
            },
          )
          .timeout(timeoutPadrao);
      if (r.statusCode == 200 && r.body.isNotEmpty) {
        return r.body;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

class RelatorioService {
  static Future<void> gerarECompartilharPdf(Projeto projeto) async {
    final bytesApi = await Api.baixarRelatorioPdfApi(projeto.id);
    if (bytesApi != null) {
      await Printing.sharePdf(
        bytes: bytesApi,
        filename: 'relatorio_projeto_${projeto.id}.pdf',
      );
      return;
    }

    final d = await Api.getDashboard(projeto.id);
    final ls = await Api.getLancamentos(projeto.id);
    final rbs = await Api.getRubricas(projeto.id);
    final money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final df = DateFormat('dd/MM/yyyy');

    final linhasOrcamento = <List<String>>[];
    double totalGeral = 0;
    for (final rb in rbs.where((r) => r.id != '0')) {
      linhasOrcamento.add([rb.nome.toUpperCase(), '', '', '']);
      for (final sub in rb.subrubricas) {
        linhasOrcamento.add([
          sub.nome,
          money.format(sub.valorUnitario),
          sub.quantidade.toStringAsFixed(0),
          money.format(sub.valorTotal),
        ]);
      }
      final subTotal = rb.subrubricas.isEmpty ? rb.limite : rb.subtotalItens;
      totalGeral += subTotal;
      linhasOrcamento.add(['', '', 'SUBTOTAL', money.format(subTotal)]);
    }
    linhasOrcamento.add(['', '', 'TOTAL', money.format(totalGeral)]);

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Header(
            level: 0,
            child: pw.Text('Relatório Financeiro - ${projeto.nome}'),
          ),
          pw.Text('Vigência: ${projeto.vigencia}'),
          pw.Text('Fonte de Recursos: ${projeto.fonte}'),
          pw.Text('Responsável: ${projeto.responsavel}'),
          pw.Text('Emitido em: ${df.format(DateTime.now())}'),
          pw.SizedBox(height: 14),
          pw.Text(
            'Resumo Financeiro',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Indicador', 'Valor'],
            data: [
              ['RECEITA', money.format(d.receita)],
              ['DESPESA', money.format(d.despesa)],
              ['SALDO FINAL', money.format(d.saldo)],
              ['ORÇAMENTO APROVADO', money.format(d.orcamento)],
              ['EXECUTADO', money.format(d.executado)],
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Itens de Orçamento por Rubrica',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Item / Rubrica', 'R\$ Unit.', 'Quant.', 'R\$ Total'],
            data: linhasOrcamento,
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Movimentações Financeiras',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Data', 'Tipo', 'Rubrica', 'Descrição', 'Situação', 'Valor'],
            data: ls
                .map((l) => [
                      df.format(l.data),
                      l.tipo,
                      l.rubricaNome,
                      l.descricao,
                      l.situacao,
                      money.format(l.valorTotal),
                    ])
                .toList(),
          ),
          if (d.alertas.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text(
              'Alertas Orçamentários',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            ...d.alertas.map((a) => pw.Text('- ${a.titulo}: ${a.mensagem}')),
          ],
        ],
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'relatorio_projeto_${projeto.id}.pdf',
    );
  }

  static String _campoCsv(String v) {
    final precisaAspas = v.contains(';') ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r');
    final escapado = v.replaceAll('"', '""');
    return precisaAspas ? '"$escapado"' : escapado;
  }

  static String _numeroCsv(double v) =>
      v.toStringAsFixed(2).replaceAll('.', ',');

  static Future<void> compartilharCsv(Projeto projeto) async {
    final csv = await gerarCsv(projeto);
    final pasta = await getTemporaryDirectory();
    final arquivo = File('${pasta.path}/relatorio_projeto_${projeto.id}.csv');
    await arquivo.writeAsString(csv);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(arquivo.path, mimeType: 'text/csv')],
        subject: 'Relatório financeiro - ${projeto.nome}',
      ),
    );
  }

  static Future<String> gerarCsv(Projeto projeto) async {
    final csvApi = await Api.baixarRelatorioCsvApi(projeto.id);
    if (csvApi != null) return csvApi;

    final ls = await Api.getLancamentos(projeto.id);
    final df = DateFormat('dd/MM/yyyy');
    final buf = StringBuffer('\uFEFF');
    buf.writeln(
        'Projeto;Data;Tipo;Rubrica;Subrubrica;Descricao;Quantidade;ValorUnitario;ValorTotal;Situacao;Autor');
    for (final l in ls) {
      buf.writeln([
        projeto.nome,
        df.format(l.data),
        l.tipo,
        l.rubricaNome,
        l.subrubricaNome ?? '',
        l.descricao,
        l.quantidade.toString().replaceAll('.', ','),
        _numeroCsv(l.valorUnit),
        _numeroCsv(l.valorTotal),
        l.situacao,
        l.autor,
      ].map(_campoCsv).join(';'));
    }
    return buf.toString();
  }
}

class TelaLogin extends StatefulWidget {
  const TelaLogin({super.key});

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final senha = TextEditingController();
  final urlCtrl = TextEditingController(text: Api.baseUrl);
  String perfil = 'coordenador';
  bool usarApi = Api.usarApiReal;
  bool carregando = false;

  @override
  void dispose() {
    email.dispose();
    senha.dispose();
    urlCtrl.dispose();
    super.dispose();
  }

  Future<void> entrar() async {
    if (!formKey.currentState!.validate()) return;
    Api.usarApiReal = usarApi;
    if (urlCtrl.text.trim().isNotEmpty) {
      Api.baseUrl = urlCtrl.text.trim();
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade700,
        ),
      );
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
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.account_balance_wallet,
                    size: 68,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Projetos Científicos',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Informe um e-mail válido'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: senha,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().length < 4)
                        ? 'Informe a senha (mín. 4 caracteres)'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: perfil,
                    decoration: const InputDecoration(
                      labelText: 'Perfil de acesso',
                      prefixIcon: Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'coordenador',
                        child: Text('Coordenador (acesso total)'),
                      ),
                      DropdownMenuItem(
                        value: 'gestor',
                        child: Text('Gestor (rubricas e lançamentos)'),
                      ),
                      DropdownMenuItem(
                        value: 'consulta',
                        child: Text('Consulta (somente leitura)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => perfil = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Conectar à API REST (JWT)'),
                            subtitle: Text(
                              usarApi
                                  ? 'Consumindo endpoints HTTPS configurados'
                                  : 'Modo demonstração com dados de exemplo',
                            ),
                            value: usarApi,
                            onChanged: (v) => setState(() => usarApi = v),
                          ),
                          if (usarApi) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: urlCtrl,
                              decoration: const InputDecoration(
                                labelText: 'URL base da API',
                                hintText: 'https://sua-api.com/api',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) {
                                if (!usarApi) return null;
                                if (v == null ||
                                    !v.trim().toLowerCase().startsWith('https://')) {
                                  return 'Informe uma URL HTTPS válida (https://...)';
                                }
                                return null;
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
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
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final buscaCtrl = TextEditingController();
  List<Projeto> projetos = [];
  bool carregando = true;
  String? erro;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  @override
  void dispose() {
    buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> carregar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    try {
      final lista = await Api.getProjetos();
      if (!mounted) return;
      setState(() => projetos = lista);
    } catch (e) {
      if (!mounted) return;
      setState(() => erro = e.toString());
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  Future<void> novoProjeto() async {
    final criado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TelaNovoProjeto()),
    );
    if (criado == true) carregar();
  }

  @override
  Widget build(BuildContext context) {
    final termo = buscaCtrl.text.trim().toLowerCase();
    final filtrados = projetos.where((p) {
      if (termo.isEmpty) return true;
      return p.nome.toLowerCase().contains(termo) ||
          p.fonte.toLowerCase().contains(termo) ||
          p.responsavel.toLowerCase().contains(termo);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Projetos'),
            Text(
              '${Api.usuario ?? ''} (${Api.perfil ?? ''})',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sair',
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: buscaCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Filtrar por projeto, fonte ou responsável...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator())
                : erro != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off, size: 52),
                              const SizedBox(height: 12),
                              Text(erro!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: carregar,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: carregar,
                        child: filtrados.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 100),
                                  Center(
                                      child: Text('Nenhum projeto encontrado.')),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(12),
                                itemCount: filtrados.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final p = filtrados[i];
                                  return Card(
                                    child: ListTile(
                                      leading: const CircleAvatar(
                                        child: Icon(Icons.science),
                                      ),
                                      title: Text(
                                        p.nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      subtitle: Text(
                                        'Vigência: ${p.vigencia}\n${p.fonte} • ${p.responsavel}\nOrçamento aprovado: ${fmt.format(p.orcamento)}',
                                      ),
                                      isThreeLine: true,
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                TelaDashboard(projeto: p),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
      floatingActionButton: Api.podeCriarProjeto
          ? FloatingActionButton.extended(
              onPressed: novoProjeto,
              icon: const Icon(Icons.add),
              label: const Text('Novo Projeto'),
            )
          : null,
    );
  }
}

class TelaNovoProjeto extends StatefulWidget {
  const TelaNovoProjeto({super.key});

  @override
  State<TelaNovoProjeto> createState() => _TelaNovoProjetoState();
}

class _TelaNovoProjetoState extends State<TelaNovoProjeto> {
  final formKey = GlobalKey<FormState>();
  final nome = TextEditingController();
  DateTime? vigenciaInicio;
  DateTime? vigenciaFim;
  final fonte = TextEditingController();
  final responsavel = TextEditingController();
  final orcamento = TextEditingController();
  bool salvando = false;

  @override
  void dispose() {
    nome.dispose();
    fonte.dispose();
    responsavel.dispose();
    orcamento.dispose();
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

  Future<void> escolherVigencia(bool inicio) async {
    final base = (inicio ? vigenciaInicio : vigenciaFim) ?? DateTime.now();
    final p = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (p == null) return;
    setState(() {
      if (inicio) {
        vigenciaInicio = p;
      } else {
        vigenciaFim = p;
      }
    });
  }

  Future<void> salvar() async {
    if (!formKey.currentState!.validate()) return;
    if (vigenciaInicio == null || vigenciaFim == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o início e o fim da vigência.')),
      );
      return;
    }
    if (vigenciaFim!.isBefore(vigenciaInicio!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('O fim da vigência deve ser posterior ao início.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar cadastro'),
        content: Text('Deseja cadastrar o projeto "${nome.text.trim()}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => salvando = true);
    try {
      await Api.criarProjeto(
        nome: nome.text.trim(),
        vigencia:
            '${DateFormat('dd/MM/yyyy').format(vigenciaInicio!)} a ${DateFormat('dd/MM/yyyy').format(vigenciaFim!)}',
        fonte: fonte.text.trim(),
        responsavel: responsavel.text.trim(),
        orcamento: parse(orcamento.text),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastrar Projeto')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: nome,
              decoration: const InputDecoration(
                labelText: 'Nome do projeto',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(vigenciaInicio == null
                        ? 'Início da vigência'
                        : DateFormat('dd/MM/yyyy').format(vigenciaInicio!)),
                    onPressed: () => escolherVigencia(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(vigenciaFim == null
                        ? 'Fim da vigência'
                        : DateFormat('dd/MM/yyyy').format(vigenciaFim!)),
                    onPressed: () => escolherVigencia(false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: fonte,
              decoration: const InputDecoration(
                labelText: 'Fonte de recursos (ex: FAPERGS, CNPq)',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: responsavel,
              decoration: const InputDecoration(
                labelText: 'Responsável',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: orcamento,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Orçamento aprovado (R\$)',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  parse(v ?? '') <= 0 ? 'Informe um valor maior que zero' : null,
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
                    : const Text('Salvar Projeto'),
              ),
            ),
          ],
        ),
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

  void atualizarTudo() => setState(() => refresh++);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.projeto.nome),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.dashboard_outlined), text: 'Resumo'),
              Tab(icon: Icon(Icons.account_tree_outlined), text: 'Orçamento'),
              Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Lançamentos'),
              Tab(icon: Icon(Icons.picture_as_pdf_outlined), text: 'Relatório'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            AbaResumo(
              key: ValueKey('resumo_$refresh'),
              projeto: widget.projeto,
            ),
            AbaRubricas(
              key: ValueKey('rubricas_$refresh'),
              projeto: widget.projeto,
              aoMudar: atualizarTudo,
            ),
            AbaLancamentos(
              key: ValueKey('lancamentos_$refresh'),
              projeto: widget.projeto,
              aoMudar: atualizarTudo,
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
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final fmtSemSimbolo = NumberFormat('#,##0.00', 'pt_BR');
  Dashboard? dash;
  List<Lancamento> lancamentos = [];
  bool carregando = true;
  bool baixandoPdf = false;
  String? erro;
  int pagina = 0;
  static const int porPagina = 4;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    try {
      final res = await Future.wait([
        Api.getDashboard(widget.projeto.id),
        Api.getLancamentos(widget.projeto.id),
      ]);
      if (!mounted) return;
      setState(() {
        dash = res[0] as Dashboard;
        lancamentos = res[1] as List<Lancamento>;
        pagina = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => erro = e.toString());
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  Future<void> baixarRelatorio() async {
    setState(() => baixandoPdf = true);
    try {
      await RelatorioService.gerarECompartilharPdf(widget.projeto);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao baixar relatório: $e')));
    } finally {
      if (mounted) setState(() => baixandoPdf = false);
    }
  }

  Widget _kpiBox(String titulo, String valor, Color corFundo, Color corTexto) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: corTexto.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: corTexto,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: corTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (erro != null || dash == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48),
              const SizedBox(height: 8),
              Text(erro ?? 'Erro ao carregar resumo', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: carregar,
                icon: const Icon(Icons.refresh),
                label: const Text('Recarregar'),
              ),
            ],
          ),
        ),
      );
    }

    final d = dash!;
    final totalItens = lancamentos.length;
    final inicioIdx = pagina * porPagina;
    final fimIdx =
        (inicioIdx + porPagina > totalItens) ? totalItens : inicioIdx + porPagina;
    final itensPagina = totalItens == 0
        ? <Lancamento>[]
        : lancamentos.sublist(inicioIdx, fimIdx);

    final maxVal = [d.receita, d.despesa, d.saldo.abs(), 1.0]
        .reduce((a, b) => a > b ? a : b);
    final cores = [
      const Color(0xFF1565C0),
      const Color(0xFF2E7D32),
      const Color(0xFFEF6C00),
      const Color(0xFF6A1B9A),
      const Color(0xFFC62828),
      const Color(0xFF00838F),
    ];

    return RefreshIndicator(
      onRefresh: carregar,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PROJETO',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Resumo Financeiro',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.projeto.fonte} • ${widget.projeto.vigencia}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: baixandoPdf ? null : baixarRelatorio,
                  icon: baixandoPdf
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download, size: 18),
                  label: const Text('Download\ndo relatório',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
          if (d.alertas.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...d.alertas.map(
              (a) => Card(
                color: a.critico
                    ? Colors.red.shade50
                    : Colors.amber.shade50,
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    a.critico ? Icons.error : Icons.warning_amber,
                    color: a.critico ? Colors.red.shade700 : Colors.orange.shade800,
                  ),
                  title: Text(
                    a.titulo,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: a.critico ? Colors.red.shade900 : Colors.orange.shade900,
                    ),
                  ),
                  subtitle: Text(a.mensagem),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kpiBox(
                  'RECEITA',
                  fmtSemSimbolo.format(d.receita),
                  const Color(0xFFE8F5E9),
                  const Color(0xFF1B5E20),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiBox(
                  'DESPESA',
                  fmtSemSimbolo.format(d.despesa),
                  const Color(0xFFFFEBEE),
                  const Color(0xFFB71C1C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _kpiBox(
            'SALDO FINAL',
            fmt.format(d.saldo),
            const Color(0xFFE3F2FD),
            const Color(0xFF0D47A1),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Resumo Financeiro — Movimentações',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 36,
                      dataRowMinHeight: 38,
                      dataRowMaxHeight: 46,
                      columnSpacing: 18,
                      columns: const [
                        DataColumn(label: Text('TIPO', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('TIPO DE DESPESA', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(
                          numeric: true,
                          label: Text('VALOR', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                      rows: itensPagina.asMap().entries.map((entry) {
                        final numLinha = inicioIdx + entry.key + 1;
                        final l = entry.value;
                        final ehRec = l.tipo == 'RECEITA';
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                '$numLinha. ${l.tipo}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: ehRec
                                      ? Colors.green.shade800
                                      : Colors.red.shade800,
                                ),
                              ),
                            ),
                            DataCell(Text(ehRec ? '-' : l.rubricaNome)),
                            DataCell(
                              Text(
                                fmt.format(l.valorTotal),
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                  const Divider(height: 1),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        totalItens == 0
                            ? '0-0 / 0'
                            : '${inicioIdx + 1}-$fimIdx / $totalItens',
                        style: const TextStyle(fontSize: 12),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: pagina > 0
                            ? () => setState(() => pagina--)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: fimIdx < totalItens
                            ? () => setState(() => pagina++)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Receita × Despesa × Saldo Final',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 210,
                    child: BarChart(
                      BarChartData(
                        maxY: maxVal * 1.15,
                        gridData: const FlGridData(show: true),
                        borderData: FlBorderData(show: false),
                        barTouchData: BarTouchData(enabled: true),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 48,
                              getTitlesWidget: (v, meta) {
                                final texto = v >= 1000
                                    ? '${(v / 1000).toStringAsFixed(0)}k'
                                    : v.toStringAsFixed(0);
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    texto,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                );
                              },
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (v, meta) {
                                const rotulos = ['Receita', 'Despesa', 'Saldo'];
                                final idx = v.toInt();
                                if (idx < 0 || idx >= rotulos.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    rotulos[idx],
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          BarChartGroupData(
                            x: 0,
                            barRods: [
                              BarChartRodData(
                                toY: d.receita,
                                color: const Color(0xFF2E7D32),
                                width: 32,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 1,
                            barRods: [
                              BarChartRodData(
                                toY: d.despesa,
                                color: const Color(0xFFC62828),
                                width: 32,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 2,
                            barRods: [
                              BarChartRodData(
                                toY: d.saldo < 0 ? 0 : d.saldo,
                                color: const Color(0xFF1565C0),
                                width: 32,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ],
                          ),
                        ],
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
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Orçamento Previsto × Executado',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(6),
                    value: d.orcamento <= 0
                        ? 0.0
                        : (d.executado / d.orcamento).clamp(0.0, 1.0).toDouble(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Previsto: ${fmt.format(d.orcamento)}'),
                      Text(
                        '${d.orcamento <= 0 ? 0 : ((d.executado / d.orcamento) * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Text('Executado: ${fmt.format(d.executado)}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Participação das Despesas por Rubrica',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (d.porRubrica.isEmpty)
                    const Text('Nenhuma despesa registrada.')
                  else ...[
                    SizedBox(
                      height: 210,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 36,
                          sections: d.porRubrica.entries
                              .toList()
                              .asMap()
                              .entries
                              .map((e) {
                            final i = e.key;
                            final item = e.value;
                            final pct = d.despesa <= 0
                                ? 0.0
                                : (item.value / d.despesa) * 100;
                            return PieChartSectionData(
                              value: item.value,
                              title: '${pct.toStringAsFixed(0)}%',
                              color: cores[i % cores.length],
                              radius: 64,
                              titleStyle: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...d.porRubrica.entries.toList().asMap().entries.map((e) {
                      final i = e.key;
                      final item = e.value;
                      final pct = d.despesa <= 0
                          ? 0.0
                          : (item.value / d.despesa) * 100;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: cores[i % cores.length],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(item.key)),
                            Text(
                              '${fmt.format(item.value)} (${pct.toStringAsFixed(1)}%)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AbaRubricas extends StatefulWidget {
  final Projeto projeto;
  final VoidCallback aoMudar;

  const AbaRubricas({
    super.key,
    required this.projeto,
    required this.aoMudar,
  });

  @override
  State<AbaRubricas> createState() => _AbaRubricasState();
}

class _AbaRubricasState extends State<AbaRubricas> {
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  List<Rubrica> rubricas = [];
  List<Lancamento> lancamentos = [];
  bool carregando = true;
  String? erro;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    try {
      final res = await Future.wait([
        Api.getRubricas(widget.projeto.id),
        Api.getLancamentos(widget.projeto.id),
      ]);
      if (!mounted) return;
      setState(() {
        rubricas =
            (res[0] as List<Rubrica>).where((r) => r.id != '0').toList();
        lancamentos = res[1] as List<Lancamento>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => erro = e.toString());
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  double parse(String s) {
    final limpo = s.trim();
    if (limpo.contains(',')) {
      return double.tryParse(limpo.replaceAll('.', '').replaceAll(',', '.')) ??
          0;
    }
    return double.tryParse(limpo) ?? 0;
  }

  Future<void> adicionarRubrica() async {
    final nomeCtrl = TextEditingController();
    final limiteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nova Rubrica'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeCtrl,
              decoration: const InputDecoration(
                labelText: 'Nome da rubrica',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limiteCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Limite orçamentário (R\$)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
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
    if (ok != true || !mounted) return;
    final nomeNovo = nomeCtrl.text.trim();
    String? problema;
    if (nomeNovo.isEmpty) {
      problema = 'Informe o nome da rubrica.';
    } else if (rubricas
        .any((r) => r.nome.toLowerCase() == nomeNovo.toLowerCase())) {
      problema = 'Já existe uma rubrica com esse nome.';
    } else if (parse(limiteCtrl.text) <= 0) {
      problema = 'Informe um limite maior que zero.';
    }
    if (problema != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problema)));
      return;
    }

    try {
      await Api.criarRubrica(
        projetoId: widget.projeto.id,
        nome: nomeCtrl.text.trim(),
        limite: parse(limiteCtrl.text),
      );
      await carregar();
      widget.aoMudar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> adicionarSubrubrica(Rubrica rubrica) async {
    final nomeCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final qtdCtrl = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Nova Subrubrica em ${rubrica.nome}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeCtrl,
              decoration: const InputDecoration(
                labelText: 'Item / Subrubrica',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: unitCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Valor unitário (R\$)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: qtdCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Quantidade',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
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
    if (ok != true || !mounted) return;
    if (nomeCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nome do item.')),
      );
      return;
    }
    if (parse(unitCtrl.text) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Informe um valor unitário maior que zero.')),
      );
      return;
    }

    try {
      await Api.criarSubrubrica(
        projetoId: widget.projeto.id,
        rubricaId: rubrica.id,
        nome: nomeCtrl.text.trim(),
        valorUnitario: parse(unitCtrl.text),
        quantidade: parse(qtdCtrl.text) <= 0 ? 1 : parse(qtdCtrl.text),
      );
      await carregar();
      widget.aoMudar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (erro != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(erro!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: carregar, child: const Text('Tentar novamente')),
          ],
        ),
      );
    }

    final totalPrevisto = rubricas.fold<double>(
      0,
      (s, r) => s + (r.subrubricas.isNotEmpty ? r.subtotalItens : r.limite),
    );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: carregar,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: const Color(0xFFE3F2FD),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ITENS DE ORÇAMENTO',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Rubricas, subrubricas e limites',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('TOTAL', style: TextStyle(fontSize: 11)),
                        Text(
                          fmt.format(totalPrevisto),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0D47A1),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...rubricas.map((rb) {
              final gasto = lancamentos
                  .where((l) =>
                      l.tipo == 'DESPESA' &&
                      l.situacao != 'CANCELADO' &&
                      l.rubricaId == rb.id)
                  .fold<double>(0, (s, l) => s + l.valorTotal);
              final limiteEfetivo = rb.limiteEfetivo;
              final pct =
                  limiteEfetivo <= 0 ? 0.0 : (gasto / limiteEfetivo);
              final estourado = limiteEfetivo > 0 && gasto > limiteEfetivo;
              final alerta = !estourado &&
                  limiteEfetivo > 0 &&
                  pct >= rb.alertaPercentual / 100;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ExpansionTile(
                  initiallyExpanded: true,
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          rb.nome,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (estourado)
                        const Chip(
                          label: Text('Excedido',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.white)),
                          backgroundColor: Colors.red,
                          visualDensity: VisualDensity.compact,
                        )
                      else if (alerta)
                        const Chip(
                          label: Text('Atenção',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.white)),
                          backgroundColor: Colors.orange,
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Previsto: ${fmt.format(limiteEfetivo)} • Executado: ${fmt.format(gasto)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: pct.clamp(0.0, 1.0).toDouble(),
                        color: estourado
                            ? Colors.red
                            : alerta
                                ? Colors.orange
                                : Colors.blue,
                      ),
                    ],
                  ),
                  children: [
                    if (rb.subrubricas.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Nenhuma subrubrica cadastrada.'),
                      )
                    else
                      ...rb.subrubricas.map(
                        (sub) => ListTile(
                          dense: true,
                          title: Text(sub.nome),
                          subtitle: Text(
                            'Unit.: ${fmt.format(sub.valorUnitario)} × Quant.: ${sub.quantidade.toStringAsFixed(0)}',
                          ),
                          trailing: Text(
                            fmt.format(sub.valorTotal),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    Container(
                      color: Colors.grey.shade100,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (Api.podeEditar)
                            TextButton.icon(
                              onPressed: () => adicionarSubrubrica(rb),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Subrubrica'),
                            )
                          else
                            const SizedBox.shrink(),
                          Text(
                            'SUBTOTAL: ${fmt.format(rb.subrubricas.isEmpty ? rb.limite : rb.subtotalItens)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 64),
          ],
        ),
      ),
      floatingActionButton: Api.podeEditar
          ? FloatingActionButton.extended(
              onPressed: adicionarRubrica,
              icon: const Icon(Icons.add),
              label: const Text('Nova Rubrica'),
            )
          : null,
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
  final buscaCtrl = TextEditingController();

  List<Rubrica> rubricas = [];
  List<Lancamento> lista = [];
  bool carregando = true;
  String? erro;
  String rubricaSel = 'Todas';
  String situacaoSel = 'Todas';
  String tipoSel = 'Todos';
  DateTime? inicio;
  DateTime? fim;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  @override
  void dispose() {
    buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> carregar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    try {
      final rbs = await Api.getRubricas(widget.projeto.id);
      final ls = await Api.getLancamentos(
        widget.projeto.id,
        rubricaId: rubricaSel == 'Todas' ? null : rubricaSel,
        situacao: situacaoSel == 'Todas' ? null : situacaoSel,
        tipo: tipoSel == 'Todos' ? null : tipoSel,
        busca: buscaCtrl.text,
        inicio: inicio,
        fim: fim,
      );
      if (!mounted) return;
      setState(() {
        rubricas = rbs;
        lista = ls;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => erro = e.toString());
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  Future<void> escolherData(bool ehInicio) async {
    final p = await showDatePicker(
      context: context,
      initialDate: (ehInicio ? inicio : fim) ?? DateTime.now(),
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

  Future<void> abrirNovo() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaNovoLancamento(projeto: widget.projeto),
      ),
    );
    if (ok == true) {
      await carregar();
      widget.aoMudar();
    }
  }

  Future<void> abrirDetalhes(Lancamento l) async {
    final mudou = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaDetalheLancamento(
          projeto: widget.projeto,
          lancamento: l,
        ),
      ),
    );
    if (mudou == true) {
      await carregar();
      widget.aoMudar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: buscaCtrl,
              onSubmitted: (_) => carregar(),
              decoration: InputDecoration(
                hintText: 'Buscar por descrição ou rubrica...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: carregar,
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 130,
                  child: DropdownButtonFormField<String>(
                    value: tipoSel,
                    decoration: const InputDecoration(
                      labelText: 'Tipo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todos', child: Text('Todos')),
                      DropdownMenuItem(value: 'RECEITA', child: Text('Receita')),
                      DropdownMenuItem(value: 'DESPESA', child: Text('Despesa')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => tipoSel = v);
                      carregar();
                    },
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: DropdownButtonFormField<String>(
                    value: rubricaSel,
                    decoration: const InputDecoration(
                      labelText: 'Rubrica',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'Todas',
                        child: Text('Todas'),
                      ),
                      ...rubricas.map(
                        (r) => DropdownMenuItem(
                          value: r.id,
                          child: Text(r.nome, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => rubricaSel = v);
                      carregar();
                    },
                  ),
                ),
                SizedBox(
                  width: 145,
                  child: DropdownButtonFormField<String>(
                    value: situacaoSel,
                    decoration: const InputDecoration(
                      labelText: 'Situação',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas')),
                      DropdownMenuItem(value: 'PENDENTE', child: Text('Pendente')),
                      DropdownMenuItem(
                          value: 'CONFIRMADO', child: Text('Confirmado')),
                      DropdownMenuItem(
                          value: 'CANCELADO', child: Text('Cancelado')),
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
                  tooltip: 'Limpar filtros',
                  onPressed: () {
                    setState(() {
                      buscaCtrl.clear();
                      inicio = null;
                      fim = null;
                      rubricaSel = 'Todas';
                      situacaoSel = 'Todas';
                      tipoSel = 'Todos';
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
          else if (erro != null)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(erro!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: carregar,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: carregar,
                child: lista.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 90),
                          Center(child: Text('Nenhum lançamento encontrado.')),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: lista.length,
                        itemBuilder: (_, i) {
                          final l = lista[i];
                          final ehRec = l.tipo == 'RECEITA';
                          return Card(
                            child: ListTile(
                              onTap: () => abrirDetalhes(l),
                              leading: CircleAvatar(
                                backgroundColor: ehRec
                                    ? Colors.green.shade50
                                    : Colors.red.shade50,
                                child: Icon(
                                  ehRec
                                      ? Icons.arrow_downward
                                      : Icons.arrow_upward,
                                  color: ehRec ? Colors.green : Colors.red,
                                ),
                              ),
                              title: Text(
                                l.descricao,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${df.format(l.data)} • ${l.rubricaNome}${l.subrubricaNome != null ? ' (${l.subrubricaNome})' : ''}\n${l.situacao} • ${l.autor}${l.anexos.isNotEmpty ? ' • ${l.anexos.length} comprovante(s)' : ''}',
                              ),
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
      floatingActionButton: Api.podeEditar
          ? FloatingActionButton.extended(
              onPressed: abrirNovo,
              icon: const Icon(Icons.add),
              label: const Text('Lançar'),
            )
          : null,
    );
  }
}

class TelaDetalheLancamento extends StatefulWidget {
  final Projeto projeto;
  final Lancamento lancamento;

  const TelaDetalheLancamento({
    super.key,
    required this.projeto,
    required this.lancamento,
  });

  @override
  State<TelaDetalheLancamento> createState() => _TelaDetalheLancamentoState();
}

class _TelaDetalheLancamentoState extends State<TelaDetalheLancamento> {
  late Lancamento atual;
  bool enviandoAnexo = false;
  bool houveAlteracao = false;

  @override
  void initState() {
    super.initState();
    atual = widget.lancamento;
  }

  Future<void> editar() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaNovoLancamento(
          projeto: widget.projeto,
          editar: atual,
        ),
      ),
    );
    if (ok == true) {
      final todos = await Api.getLancamentos(widget.projeto.id);
      final encontrado = todos.where((e) => e.id == atual.id);
      if (encontrado.isNotEmpty && mounted) {
        setState(() {
          atual = encontrado.first;
          houveAlteracao = true;
        });
      }
    }
  }

  Future<void> anexar(Future<ArquivoAnexo?> Function() origem) async {
    setState(() => enviandoAnexo = true);
    try {
      final arq = await origem();
      if (arq == null) return;
      final info = await Api.enviarAnexo(atual.id, arq.bytes, arq.nome);
      if (!mounted) return;
      setState(() {
        if (!atual.anexos.any((a) => a.id == info.id)) {
          atual.anexos.add(info);
        }
        houveAlteracao = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comprovante enviado com sucesso.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => enviandoAnexo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final df = DateFormat('dd/MM/yyyy');
    final dtf = DateFormat('dd/MM/yyyy HH:mm');
    final ehRec = atual.tipo == 'RECEITA';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, houveAlteracao);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detalhes do Lançamento'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, houveAlteracao),
          ),
          actions: [
            if (Api.podeEditar)
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit),
                onPressed: editar,
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Chip(
                          label: Text(atual.tipo),
                          backgroundColor: ehRec
                              ? Colors.green.shade100
                              : Colors.red.shade100,
                        ),
                        Chip(label: Text(atual.situacao)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      atual.descricao,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      fmt.format(atual.valorTotal),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: ehRec ? Colors.green.shade800 : Colors.red.shade800,
                      ),
                    ),
                    const Divider(height: 24),
                    Text('Data: ${df.format(atual.data)}'),
                    Text('Rubrica: ${atual.rubricaNome}'),
                    if (atual.subrubricaNome != null)
                      Text('Subrubrica: ${atual.subrubricaNome}'),
                    Text(
                      'Quantidade: ${atual.quantidade} × Unitário: ${fmt.format(atual.valorUnit)}',
                    ),
                    Text('Registrado por: ${atual.autor} em ${dtf.format(atual.criadoEm)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Comprovantes',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (Api.podeEditar)
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Câmera',
                                onPressed: enviandoAnexo
                                    ? null
                                    : () => anexar(
                                        () => selecionarFoto(ImageSource.camera)),
                                icon: const Icon(Icons.camera_alt_outlined),
                              ),
                              IconButton(
                                tooltip: 'Arquivo (PDF ou imagem)',
                                onPressed: enviandoAnexo
                                    ? null
                                    : () => anexar(selecionarArquivo),
                                icon: const Icon(Icons.attach_file),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (enviandoAnexo) const LinearProgressIndicator(),
                    if (atual.anexos.isEmpty)
                      const Text('Nenhum comprovante anexado.')
                    else
                      ...atual.anexos.map(
                        (a) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: (a.bytes != null && a.ehImagem)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.memory(
                                    a.bytes!,
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : const Icon(Icons.description_outlined),
                          title: Text(a.nome),
                          subtitle: a.url != null ? Text(a.url!) : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Histórico de Movimentações',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (atual.historico.isEmpty)
                      const Text('Sem registros de histórico.')
                    else
                      ...atual.historico.map(
                        (h) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.history, size: 20),
                          title: Text(h.acao),
                          subtitle: Text('${h.autor} • ${dtf.format(h.data)}'),
                        ),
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

class TelaNovoLancamento extends StatefulWidget {
  final Projeto projeto;
  final Lancamento? editar;

  const TelaNovoLancamento({
    super.key,
    required this.projeto,
    this.editar,
  });

  @override
  State<TelaNovoLancamento> createState() => _TelaNovoLancamentoState();
}

class _TelaNovoLancamentoState extends State<TelaNovoLancamento> {
  final formKey = GlobalKey<FormState>();
  final descricao = TextEditingController();
  final qtd = TextEditingController(text: '1');
  final valor = TextEditingController();
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  List<Rubrica> rubricas = [];
  bool carregandoRubricas = true;
  String tipo = 'DESPESA';
  String situacao = 'PENDENTE';
  DateTime data = DateTime.now();
  Rubrica? rubrica;
  String? subrubricaNome;
  ArquivoAnexo? anexo;
  Lancamento? salvo;
  bool salvando = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editar;
    if (e != null) {
      tipo = e.tipo;
      situacao = e.situacao;
      data = e.data;
      descricao.text = e.descricao;
      qtd.text = e.quantidade.toString();
      valor.text = e.valorUnit.toStringAsFixed(2).replaceAll('.', ',');
      subrubricaNome = e.subrubricaNome;
    } else {
      data = _dataDentroDaVigencia(data);
    }
    _carregarRubricas();
  }

  Future<void> _carregarRubricas() async {
    try {
      final lista = await Api.getRubricas(widget.projeto.id);
      if (!mounted) return;
      setState(() {
        rubricas = lista;
        if (widget.editar != null) {
          final achada = lista.where((r) => r.id == widget.editar!.rubricaId);
          if (achada.isNotEmpty) rubrica = achada.first;
        }
        carregandoRubricas = false;
      });
    } catch (_) {
      if (mounted) setState(() => carregandoRubricas = false);
    }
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

  double get totalCalculado => parse(qtd.text) * parse(valor.text);

  Future<void> escolherAnexo(Future<ArquivoAnexo?> Function() origem) async {
    try {
      final a = await origem();
      if (a == null) return;
      setState(() => anexo = a);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  DateTime _dataDentroDaVigencia(DateTime d) {
    final ini = widget.projeto.inicioVigencia;
    final fim = widget.projeto.fimVigencia;
    if (ini != null && d.isBefore(ini)) return ini;
    if (fim != null && d.isAfter(fim)) return fim;
    return d;
  }

  List<Rubrica> get rubricasDoTipo => rubricas
      .where((r) => tipo == 'RECEITA' ? r.id == '0' : r.id != '0')
      .toList();

  Future<void> salvar() async {
    if (!formKey.currentState!.validate()) return;
    if (rubrica == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a rubrica.')),
      );
      return;
    }

    final ini = widget.projeto.inicioVigencia;
    final fimVig = widget.projeto.fimVigencia;
    final dia = DateTime(data.year, data.month, data.day);
    if ((ini != null && dia.isBefore(ini)) ||
        (fimVig != null && dia.isAfter(fimVig))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'A data deve estar dentro da vigência do projeto (${widget.projeto.vigencia}).'),
        ),
      );
      return;
    }

    final existente = salvo ?? widget.editar;
    final limite = rubrica!.limiteEfetivo;
    double jaExecutado = 0;
    if (tipo == 'DESPESA' && situacao != 'CANCELADO' && limite > 0) {
      try {
        final doProjeto = await Api.getLancamentos(
          widget.projeto.id,
          rubricaId: rubrica!.id,
          tipo: 'DESPESA',
        );
        jaExecutado = doProjeto
            .where((l) => l.situacao != 'CANCELADO' && l.id != existente?.id)
            .fold<double>(0, (s, l) => s + l.valorTotal);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
        return;
      }
    }
    if (!mounted) return;
    final acumulado = jaExecutado + totalCalculado;
    final avisoLimite = tipo == 'DESPESA' &&
        situacao != 'CANCELADO' &&
        limite > 0 &&
        acumulado > limite;

    final confirma = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar lançamento'),
        content: Text(
          '${existente == null ? 'Deseja salvar' : 'Deseja atualizar'} este lançamento de ${fmt.format(totalCalculado)}?'
          '${avisoLimite ? '\n\nAtenção: com este valor a rubrica ${rubrica!.nome} chega a ${fmt.format(acumulado)}, acima do limite de ${fmt.format(limite)}.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirma != true) return;

    setState(() => salvando = true);
    try {
      Lancamento resultado;
      if (existente == null) {
        resultado = await Api.criarLancamento(
          projetoId: widget.projeto.id,
          tipo: tipo,
          data: data,
          descricao: descricao.text.trim(),
          rubrica: rubrica!,
          subrubricaNome: subrubricaNome,
          quantidade: parse(qtd.text),
          valorUnit: parse(valor.text),
          situacao: situacao,
        );
      } else {
        resultado = await Api.atualizarLancamento(
          original: existente,
          tipo: tipo,
          data: data,
          descricao: descricao.text.trim(),
          rubrica: rubrica!,
          subrubricaNome: subrubricaNome,
          quantidade: parse(qtd.text),
          valorUnit: parse(valor.text),
          situacao: situacao,
        );
      }
      salvo = resultado;
      if (anexo != null) {
        try {
          await Api.enviarAnexo(resultado.id, anexo!.bytes, anexo!.nome);
          anexo = null;
        } catch (e) {
          throw ApiException(
              'O lançamento foi salvo, mas o comprovante não foi enviado ($e). Toque em salvar novamente para reenviar.');
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final subOpcoes = rubrica?.subrubricas ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.editar == null ? 'Novo Lançamento' : 'Editar Lançamento'),
      ),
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
                if (v == null) return;
                setState(() {
                  tipo = v;
                  final permitidas = rubricasDoTipo;
                  if (rubrica != null && !permitidas.contains(rubrica)) {
                    rubrica = null;
                    subrubricaNome = null;
                  }
                  if (v == 'RECEITA' && permitidas.isNotEmpty) {
                    rubrica = permitidas.first;
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text('Data: ${df.format(data)}'),
              onPressed: () async {
                final p = await showDatePicker(
                  context: context,
                  initialDate: _dataDentroDaVigencia(data),
                  firstDate: widget.projeto.inicioVigencia ?? DateTime(2020),
                  lastDate: widget.projeto.fimVigencia ?? DateTime(2035),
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
            if (carregandoRubricas)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<Rubrica>(
                value: rubricasDoTipo.contains(rubrica) ? rubrica : null,
                decoration: const InputDecoration(
                  labelText: 'Rubrica',
                  border: OutlineInputBorder(),
                ),
                items: rubricasDoTipo
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.nome)))
                    .toList(),
                onChanged: (v) => setState(() {
                  rubrica = v;
                  subrubricaNome = null;
                }),
                validator: (v) => v == null ? 'Selecione a rubrica' : null,
              ),
            if (subOpcoes.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: subOpcoes.any((s) => s.nome == subrubricaNome)
                    ? subrubricaNome
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Subrubrica / Item (opcional)',
                  border: OutlineInputBorder(),
                ),
                items: subOpcoes
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.nome,
                        child: Text(s.nome, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  setState(() {
                    subrubricaNome = v;
                    if (v != null && descricao.text.trim().isEmpty) {
                      descricao.text = v;
                    }
                    final item = subOpcoes.where((s) => s.nome == v);
                    if (item.isNotEmpty && valor.text.trim().isEmpty) {
                      valor.text = item.first.valorUnitario
                          .toStringAsFixed(2)
                          .replaceAll('.', ',');
                    }
                  });
                },
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: qtd,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantidade',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => parse(v ?? '') <= 0 ? 'Inválido' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: valor,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Valor unitário (R\$)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => parse(v ?? '') <= 0 ? 'Inválido' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Valor total calculado:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    fmt.format(totalCalculado),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                ],
              ),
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
                DropdownMenuItem(value: 'CONFIRMADO', child: Text('Confirmado')),
                DropdownMenuItem(value: 'CANCELADO', child: Text('Cancelado')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => situacao = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        escolherAnexo(() => selecionarFoto(ImageSource.camera)),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Foto'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => escolherAnexo(selecionarArquivo),
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Arquivo'),
                  ),
                ),
              ],
            ),
            if (anexo != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Anexo selecionado: ${anexo!.nome}'),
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
                    : const Text('Salvar Lançamento'),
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
  bool gerandoPdf = false;
  bool gerandoCsv = false;

  Future<void> gerarPdf() async {
    setState(() => gerandoPdf = true);
    try {
      await RelatorioService.gerarECompartilharPdf(widget.projeto);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao gerar PDF: $e')));
    } finally {
      if (mounted) setState(() => gerandoPdf = false);
    }
  }

  Future<void> gerarPlanilha() async {
    setState(() => gerandoCsv = true);
    try {
      await RelatorioService.compartilharCsv(widget.projeto);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao gerar CSV: $e')));
    } finally {
      if (mounted) setState(() => gerandoCsv = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.assessment_outlined, size: 72),
              const SizedBox(height: 16),
              const Text(
                'Exporte o resumo financeiro, itens de orçamento, lançamentos e alertas em PDF ou planilha CSV.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: gerandoPdf ? null : gerarPdf,
                  icon: gerandoPdf
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf),
                  label: Text(gerandoPdf
                      ? 'Gerando PDF...'
                      : 'Download do Relatório (PDF)'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: gerandoCsv ? null : gerarPlanilha,
                  icon: gerandoCsv
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.table_chart_outlined),
                  label: Text(gerandoCsv
                      ? 'Gerando Planilha...'
                      : 'Exportar Planilha (CSV)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
