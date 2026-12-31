import 'package:url_launcher/url_launcher.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GlicemiaApp());
}

class GlicemiaApp extends StatelessWidget {
  const GlicemiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Glicemia Smart',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F8F8),
      ),
      home: const TelaPrincipal(),
    );
  }
}

class TelaPrincipal extends StatefulWidget {
  const TelaPrincipal({super.key});

  @override
  State<TelaPrincipal> createState() => _TelaPrincipalState();
}

class _TelaPrincipalState extends State<TelaPrincipal> {
  final TextEditingController controller = TextEditingController();

  List<Map<String, dynamic>> registros = [];
  bool carregando = true;
  bool salvando = false;

  @override
  void initState() {
    super.initState();
    carregarRegistros();
  }

  Future<void> carregarRegistros() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dados = prefs.getString('registros_glicemia');

      if (!mounted) return;

      setState(() {
        if (dados != null) {
          registros = List<Map<String, dynamic>>.from(jsonDecode(dados));
        }
        carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => carregando = false);
      mensagem('Não foi possível carregar os registros.');
    }
  }

  Future<bool> salvarRegistros(List<Map<String, dynamic>> novos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString('registros_glicemia', jsonEncode(novos));
    } catch (e) {
      return false;
    }
  }

  void mensagem(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  String classificar(double valor) {
    if (valor < 70) return 'Glicemia baixa';
    if (valor <= 180) return 'Dentro da faixa';
    return 'Glicemia elevada';
  }

  Color corGlicemia(double valor) {
    if (valor < 70) return Colors.orange;
    if (valor <= 180) return Colors.green;
    return Colors.red;
  }

  Future<void> registrar() async {
    if (salvando || carregando) return;

    final valor = double.tryParse(controller.text.trim().replaceAll(',', '.'));

    if (valor == null || !valor.isFinite || valor <= 0) {
      mensagem('Informe um valor válido.');
      return;
    }

    final novos = [
      <String, dynamic>{
        'valor': valor,
        'data': DateTime.now().toIso8601String(),
      },
      ...registros,
    ];

    setState(() => salvando = true);

    final sucesso = await salvarRegistros(novos);

    if (!mounted) return;

    setState(() {
      if (sucesso) registros = novos;
      salvando = false;
    });

    if (sucesso) {
      controller.clear();
      mensagem('Glicemia registrada com sucesso!');
    } else {
      mensagem('Não foi possível salvar o registro.');
    }
  }

  double get media {
    if (registros.isEmpty) return 0;

    final soma = registros.fold<double>(
      0,
      (total, item) => total + (item['valor'] as num).toDouble(),
    );

    return soma / registros.length;
  }

  double get percentualNaFaixa {
    if (registros.isEmpty) return 0;

    final quantidade = registros.where((item) {
      final valor = (item['valor'] as num).toDouble();
      return valor >= 70 && valor <= 180;
    }).length;

    return quantidade / registros.length * 100;
  }

  String formatarData(String texto) {
    final data = DateTime.parse(texto);

    String dois(int n) => n.toString().padLeft(2, '0');

    return '${dois(data.day)}/${dois(data.month)}/${data.year}'
        ' - ${dois(data.hour)}:${dois(data.minute)}';
  }

  Future<void> excluir(int index) async {
    if (salvando) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir registro'),
        content: const Text('Deseja realmente excluir esta medição?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (!mounted || confirmar != true || salvando) return;

    final novos = List<Map<String, dynamic>>.from(registros);
    novos.removeAt(index);

    setState(() => salvando = true);

    final sucesso = await salvarRegistros(novos);

    if (!mounted) return;

    setState(() {
      if (sucesso) registros = novos;
      salvando = false;
    });

    mensagem(
      sucesso ? 'Registro excluído.' : 'Não foi possível excluir o registro.',
    );
  }

  Widget cartao(String titulo, String valor, IconData icone, Color cor) {
    return Card(
      elevation: 1,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: cor, size: 28),
            const SizedBox(height: 12),
            Text(
              titulo,
              style: const TextStyle(color: Colors.black54, fontSize: 14),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valor,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: cor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget painelIndicadores() {
    final ultima = registros.isEmpty
        ? null
        : (registros.first['valor'] as num).toDouble();

    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: constraints.maxWidth >= 750 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          mainAxisExtent: 175,
          children: [
            cartao(
              'Última medição',
              ultima == null ? '--' : '${ultima.toStringAsFixed(1)} mg/dL',
              Icons.water_drop,
              ultima == null ? Colors.teal : corGlicemia(ultima),
            ),
            cartao(
              'Média glicêmica',
              registros.isEmpty ? '--' : '${media.toStringAsFixed(1)} mg/dL',
              Icons.analytics,
              Colors.blue,
            ),
            cartao(
              'Total de registros',
              '${registros.length}',
              Icons.list_alt,
              Colors.indigo,
            ),
            cartao(
              'Registros na faixa',
              registros.isEmpty
                  ? '--'
                  : '${percentualNaFaixa.toStringAsFixed(1)}%',
              Icons.check_circle,
              Colors.green,
            ),
          ],
        );
      },
    );
  }

  Widget grafico() {
    final dados = registros.take(15).toList().reversed.toList();

    final pontos = List.generate(
      dados.length,
      (index) =>
          FlSpot(index.toDouble(), (dados[index]['valor'] as num).toDouble()),
    );

    double maximo = 250;

    for (final ponto in pontos) {
      if (ponto.y > maximo) maximo = ponto.y;
    }

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Evolução glicêmica',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const Text(
              'Últimas 15 medições (mg/dL)',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 25),
            SizedBox(
              height: 230,
              child: pontos.isEmpty
                  ? const Center(
                      child: Text(
                        'Registre uma medição para visualizar o gráfico.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        minX: 0,
                        maxX: pontos.length <= 1
                            ? 1
                            : (pontos.length - 1).toDouble(),
                        minY: 0,
                        maxY: maximo * 1.15,
                        rangeAnnotations: RangeAnnotations(
                          horizontalRangeAnnotations: [
                            HorizontalRangeAnnotation(
                              y1: 70,
                              y2: 180,
                              color: Colors.green.withAlpha(25),
                            ),
                          ],
                        ),
                        gridData: const FlGridData(
                          show: true,
                          drawVerticalLine: false,
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 45,
                            ),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: pontos,
                            isCurved: false,
                            color: Colors.teal,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(
                              show: true,
                              color: Colors.teal.withAlpha(20),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Área verde: faixa ilustrativa de 70 a 180 mg/dL.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget formulario() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nova medição',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onSubmitted: (_) => registrar(),
              decoration: const InputDecoration(
                labelText: 'Glicemia (mg/dL)',
                hintText: 'Exemplo: 110',
                prefixIcon: Icon(Icons.water_drop),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: salvando ? null : registrar,
              icon: const Icon(Icons.add),
              label: const Text('Registrar glicemia'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(18)),
            ),
          ],
        ),
      ),
    );
  }

  Widget historico() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Histórico de medições',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            if (registros.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('Nenhuma medição registrada.')),
              ),
            ...List.generate(registros.length, (index) {
              final item = registros[index];
              final valor = (item['valor'] as num).toDouble();
              final cor = corGlicemia(valor);

              return Card(
                color: const Color(0xFFF7FAFA),
                elevation: 0,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cor.withAlpha(30),
                    child: Icon(Icons.water_drop, color: cor),
                  ),
                  title: Text(
                    '${valor.toStringAsFixed(1)} mg/dL',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${classificar(valor)}\n'
                    '${formatarData(item['data'] as String)}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: 'Excluir registro',
                    onPressed: salvando ? null : () => excluir(index),
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.monitor_heart),
            SizedBox(width: 10),
            Text('Glicemia Smart'),
          ],
        ),
      ),
      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Painel de acompanhamento',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Acompanhe seus registros de glicemia.',
                        style: TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 20),
                      painelIndicadores(),
                      const SizedBox(height: 15),
                      formulario(),
                      const SizedBox(height: 15),
                      grafico(),
                      const SizedBox(height: 15),
                      historico(),
                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(16),
                          ),
                          icon: const Icon(Icons.rate_review_outlined),
                          label: const Text('Avaliar aplicativo'),
                          onPressed: () async {
                            final url = Uri.parse(
                              'https://forms.gle/kzy7pSfDyCmo7prFA',
                            );

                            try {
                              if (!await launchUrl(url)) {
                                throw Exception('Não foi possível abrir');
                              }
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Não foi possível abrir o formulário.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Aplicativo educacional. As metas glicêmicas '
                        'são individuais. A faixa apresentada é '
                        'ilustrativa e não substitui orientação médica. '
                        'A porcentagem representa os registros na faixa, '
                        'não o tempo na faixa.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Glicemia Smart | Versão 2.0\n'
                        'Projeto de Atividade Extensionista',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.teal, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
