import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart' show MidiDevice;
import 'package:score_bridge/score_bridge.dart' show kDefaultBarColor;

import 'package:zywny_audio/soundfont_store.dart';
import 'package:zywny_auth/zywny_auth.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

import '../about/about_screen.dart';
import '../auth/account_settings_section.dart';
import '../diag/audio_recording_help.dart';
import '../diag/audio_recording_service.dart' show audioRecordingSupported;
import '../diag/bug_report_scope.dart';

import 'package:zywny_music/chord.dart' show ChordNotation;
import 'package:zywny_music/note_names.dart' show NoteNaming;

import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../midi/midi_device_picker.dart';
import '../practice/latency_meter_screen.dart';
import '../practice/practice_colors.dart';
import '../trail/trail_stage.dart' show kTrailSpeeds;
import '../trail/trail_widgets.dart';

import 'package:zywny_library/library_installer.dart';
import 'package:zywny_library/library_cubit.dart';
import 'package:zywny_library/library_term_scope.dart';

import '../ui/device_kind.dart';
import '../settings/settings_cubit.dart';
import '../settings/color_picker.dart';
import 'general_settings_cubit.dart';
import 'libraries_section.dart';

/// Abre o seletor de arquivos para um `.sf2` e devolve os bytes; `null` se
/// o usuário cancelou. No Android o filtro por extensão volta vazio (o SAF
/// casa por tipo MIME), então lá não se filtra.
Future<Uint8List?> pickSoundFontBytes() async {
  final file = await openFile(
    acceptedTypeGroups: [
      !kIsWeb && Platform.isAndroid
          ? const XTypeGroup(label: 'soundfont')
          : const XTypeGroup(label: 'soundfont', extensions: ['sf2']),
    ],
  );
  return file?.readAsBytes();
}

/// O que só existe com uma partitura aberta — o motor de áudio ligado, o
/// monitor MIDI, a calibração — e que por isso a tela de partitura entrega
/// ao painel. Aberto pela biblioteca, o painel fica sem estas linhas.
@immutable
class LiveSettingsActions {
  const LiveSettingsActions({
    required this.busy,
    required this.monitorOn,
    required this.onMonitorChanged,
    required this.inputLatencyMs,
    required this.onCalibrate,
    required this.onOpenMidiPanel,
  });

  /// O motor de áudio está abrindo (carregando o `.sf2`): som e monitor
  /// esperam.
  final bool busy;

  /// Monitor MIDI (M02): o teclado soa pelo app — preferência guardada por
  /// dispositivo.
  final bool monitorOn;
  final ValueChanged<bool> onMonitorChanged;

  final double inputLatencyMs;
  final VoidCallback onCalibrate;
  final VoidCallback onOpenMidiPanel;
}

/// Painel das configurações **gerais** — som, teclado MIDI e cores: o que
/// vale para qualquer hino. (O que é de um hino só está no `LayoutPanel`.)
///
/// Tudo o que é valor mora em [settings], que grava cada mudança na hora;
/// quem precisa reagir (a tela de partitura) escuta o próprio [settings].
class GeneralSettingsPanel extends StatelessWidget {
  const GeneralSettingsPanel({
    super.key,
    required this.settings,
    required this.midiDeviceManager,
    required this.clock,
    required this.customSoundFont,
    required this.onChooseSoundFont,
    required this.onResetSoundFont,
    required this.onClose,
    this.live,
    this.libraries,
    this.courses,
    this.onTutorial,
    this.authStore,
    this.showTrail = true,
    this.showTranspose = true,
    this.showPageBar = true,
  });

  final SettingsCubit settings;
  final MidiDeviceManager midiDeviceManager;

  /// O relógio do app (CT05f): o atraso de "Reportar um bug" é dele.
  final AppClock clock;

  /// O usuário escolheu um `.sf2` próprio (senão vale o TimGM6mb embutido).
  final bool customSoundFont;
  final VoidCallback onChooseSoundFont;
  final VoidCallback onResetSoundFont;
  final VoidCallback onClose;
  final LiveSettingsActions? live;

  /// A seção Bibliotecas — só nas configurações abertas pela biblioteca;
  /// com uma partitura aberta, trocar de biblioteca não faz sentido.
  final Widget? libraries;

  /// A seção Cursos (I04) — junto da de bibliotecas, pelo mesmo motivo.
  final Widget? courses;

  /// "Rever o tutorial": quem abriu o painel sabe fechá-lo e mostrar o
  /// passeio da tela dele. `null` esconde o item (sem tutorial nesta tela).
  final VoidCallback? onTutorial;

  /// A sessão conectada (D02): com ela, o painel mostra a seção "Conta"
  /// (apelido, e-mail, código do aluno, sair e apagar a conta). `null`
  /// (os testes) esconde a seção.
  final AuthStore? authStore;

  /// A seção Trilha de estudo (o N dos trechos, as etapas por mão e os
  /// andamentos), que é dos hinos. O aprendizado a desliga: lá a mão, o
  /// tamanho e o andamento são do próprio exercício.
  final bool showTrail;

  /// A opção "Abrir as músicas já sem acidentes", que é das músicas (o
  /// transpor). Sem ela, a tela não mostra a seção Transpor.
  final bool showTranspose;

  /// A barra que varre a página na virada (cor). Só a virada paginada a usa;
  /// onde a partitura rola, a cor não aparece e a linha sai.
  final bool showPageBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 6,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Configurações gerais',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        'valem para ${LibraryTermScope.of(context).todos} '
                        '${LibraryTermScope.of(context).os} '
                        '${LibraryTermScope.of(context).plural}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: BlocBuilder<SettingsCubit, SettingsState>(
              bloc: settings,
              builder: (context, _) => _lista(context),
            ),
          ),
        ],
      ),
    );
  }

  /// A lista de ajustes; refaz-se quando o teclado conectado muda (o MIDI).
  Widget _lista(BuildContext context) =>
      BlocSelector<MidiDeviceManager, MidiDeviceState, MidiDevice?>(
        bloc: midiDeviceManager,
        selector: (state) => state.connected,
        builder: (context, _) => ListView(children: _rows(context)),
      );

  List<Widget> _rows(BuildContext context) => [
    if (authStore != null) AccountSettingsSection(store: authStore!),
    ?libraries,
    ?courses,
    ..._soundRows(context),
    ..._midiRows(context),
    ..._telaRows(context),
    ..._textRows(context),
    if (showTranspose) ..._transposeRows(),
    ..._rhythmRows(context),
    if (showTrail) ..._trailRows(context),
    ..._colorRows(),
    ..._helpRows(context),
    ..._advancedRows(context),
    const ZGap(ZSpace.m),
  ];

  /// O som: se toca e por onde sai (o app ou o teclado). O timbre do piano e a
  /// saída pelo teclado são ajustes: ficam em [_advancedRows].
  List<Widget> _soundRows(BuildContext context) {
    final busy = live?.busy ?? false;
    final t = context.zt;
    return [
      const _Header('Som'),
      SwitchListTile(
        dense: true,
        title: const Text('Som'),
        subtitle: const Text('o app toca a música'),
        value: settings.state.soundOn,
        onChanged: busy ? null : (v) => settings.setSoundOn(v),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(t.space.l, t.space.xs, t.space.l, 0),
        child: Text('O som sai por', style: t.text.captionSmall),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(
          t.space.l,
          t.space.xs,
          t.space.l,
          t.space.s,
        ),
        child: SegmentedButton<SoundOutput>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: SoundOutput.appSynth,
              icon: const Icon(Icons.graphic_eq, size: 18),
              label: Text(_capitalized(deviceNoun(context))),
            ),
            const ButtonSegment(
              value: SoundOutput.midiKeyboard,
              icon: Icon(Icons.piano, size: 18),
              label: Text('Teclado'),
            ),
          ],
          selected: {settings.state.output},
          onSelectionChanged: busy ? null : (s) => settings.setOutput(s.first),
        ),
      ),
    ];
  }

  /// O timbre do piano dos ajustes avançados: trocar pelo .sf2 escolhido, ou
  /// voltar ao padrão.
  List<Widget> _soundFontRows(bool busy) => [
    // Na Web não há onde guardar o .sf2 escolhido (W04): só o padrão.
    if (!kIsWeb)
      ListTile(
        dense: true,
        leading: const Icon(Icons.library_music, size: 20),
        title: const Text('Timbre do piano'),
        subtitle: Text(customSoundFont ? 'personalizado' : 'padrão'),
        trailing: const _RowAction('Trocar'),
        onTap: busy ? null : onChooseSoundFont,
      ),
    if (customSoundFont)
      ListTile(
        dense: true,
        leading: const Icon(Icons.restore, size: 20),
        title: const Text('Voltar ao timbre padrão'),
        onTap: busy ? null : onResetSoundFont,
      ),
  ];

  /// O teclado MIDI: o aparelho e, com ele conectado, o monitor (ouvir o que o
  /// aluno toca). O medidor de latência e o atraso estão em [_advancedRows].
  List<Widget> _midiRows(BuildContext context) {
    final device = midiDeviceManager.state.connected;
    return [
      const _Header('Teclado MIDI'),
      ListTile(
        dense: true,
        leading: Icon(
          device == null ? Icons.piano_outlined : Icons.piano,
          size: 20,
        ),
        title: const Text('Teclado MIDI'),
        subtitle: Text(device?.name ?? 'nenhum conectado'),
        trailing: _RowAction(device == null ? 'Conectar' : 'Trocar'),
        onTap: () =>
            unawaited(showMidiDevicePicker(context, midiDeviceManager)),
      ),
      ..._monitorRows(context),
    ];
  }

  /// O monitor: ouvir o que o aluno toca pelo teclado. Sem as ações ao vivo,
  /// nada.
  List<Widget> _monitorRows(BuildContext context) {
    final live = this.live;
    if (live == null) return const [];
    return [
      SwitchListTile(
        dense: true,
        title: Text('Ouvir o que eu toco pelo ${deviceNoun(context)}'),
        subtitle: const Text('para teclado sem som próprio'),
        value: live.monitorOn,
        onChanged: live.busy ? null : live.onMonitorChanged,
      ),
    ];
  }

  /// Os ajustes técnicos do teclado ao vivo: o atraso (que a calibração põe) e
  /// as teclas que chegam. Sem as ações ao vivo, nada.
  List<Widget> _liveAdvancedRows() {
    final live = this.live;
    if (live == null) return const [];
    final device = midiDeviceManager.state.connected;
    return [
      ListTile(
        dense: true,
        leading: const Icon(Icons.timer_outlined, size: 20),
        title: const Text('Atraso do teclado'),
        subtitle: Text(
          live.inputLatencyMs == 0
              ? 'não ajustado'
              : '${live.inputLatencyMs.round()} ms',
        ),
        trailing: const _RowAction('Ajustar'),
        enabled: device != null,
        onTap: live.onCalibrate,
      ),
      ListTile(
        dense: true,
        leading: const Icon(Icons.keyboard_alt_outlined, size: 20),
        title: const Text('Ver as teclas que chegam'),
        onTap: live.onOpenMidiPanel,
      ),
    ];
  }

  /// Os ajustes técnicos e de diagnóstico, recolhidos no fim das configurações
  /// (UX12, decisão 3 da avaliação das telas): o atraso e o medidor de
  /// latência do teclado e do som, a saída pelo teclado, o timbre do piano, o
  /// aviso da repetição de compasso e a gravação do microfone. O aluno do dia a
  /// dia não precisa deles.
  List<Widget> _advancedRows(BuildContext context) => [
    ExpansionTile(
      key: const ValueKey('configuracoes-avancado'),
      leading: const Icon(Icons.tune, size: 20),
      title: const Text('Avançado'),
      subtitle: const Text('ajuste fino e diagnóstico'),
      shape: const Border(),
      collapsedShape: const Border(),
      children: [
        ..._midiAdvancedRows(),
        ..._soundAdvancedRows(),
        ..._repeatNoticeRows(context),
        if (BugReportScope.current != null && audioRecordingSupported) ...[
          const _Header('Gravar o som do microfone'),
          const AudioRecordingHelp(),
        ],
      ],
    ),
  ];

  /// O teclado MIDI nos ajustes: o medidor de latência (com o teclado
  /// conectado), o atraso e as teclas que chegam (com o teclado ao vivo).
  List<Widget> _midiAdvancedRows() {
    final device = midiDeviceManager.state.connected;
    return [
      if (device != null)
        _LatencyMeterTile(devices: midiDeviceManager, device: device),
      ..._liveAdvancedRows(),
    ];
  }

  /// A saída pelo teclado (o instrumento da partitura) e o timbre do piano.
  List<Widget> _soundAdvancedRows() {
    final busy = live?.busy ?? false;
    final toMidi = settings.state.output == SoundOutput.midiKeyboard;
    return [
      if (toMidi)
        SwitchListTile(
          dense: true,
          title: const Text('Trocar o timbre do teclado'),
          subtitle: const Text('usa o instrumento da partitura'),
          value: settings.state.useScoreInstruments,
          onChanged: (v) => settings.setUseScoreInstruments(v),
        ),
      ..._soundFontRows(busy),
    ];
  }

  /// A tela: o tamanho de tudo na interface. Um controle só aumenta ou
  /// diminui os espaços, os textos, os cantos e os alvos de toque juntos,
  /// porque o resto da interface é relativo aos tokens.
  List<Widget> _telaRows(BuildContext context) {
    final fator = settings.state.interfaceScale;
    return [
      const _Header('Tela'),
      _SliderRow(
        label: 'Tamanho da interface',
        value: fator,
        min: kMinInterfaceScale,
        max: kMaxInterfaceScale,
        step: 0.05,
        formatValue: (v) => '${(v * 100).round()}%',
        onChanged: (v) => settings.setInterfaceScale(v),
      ),
      if (fator != 1.0)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.zt.space.l),
          child: Text(
            'A partitura da lição cresce junto; a do exercício e dos treinos '
            'segue o tamanho da caixa onde aparece.',
            style: context.zt.text.captionSmall,
          ),
        ),
    ];
  }

  /// O texto: o nome das notas e a cifra (um curso pode fixar a sua).
  List<Widget> _textRows(BuildContext context) {
    final t = context.zt;
    return [
      const _Header('Texto'),
      Padding(
        padding: EdgeInsets.fromLTRB(
          t.space.l,
          t.space.xs,
          t.space.l,
          t.space.s,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _noteNamesPart(context),
            const ZGap(ZSpace.m),
            _chordNotationPart(context),
          ],
        ),
      ),
    ];
  }

  /// Os nomes das notas: Dó-Ré-Mi ou C-D-E.
  Widget _noteNamesPart(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Nomes das notas',
        style: context.zt.text.caption.copyWith(fontWeight: FontWeight.w500),
      ),
      const ZGap(ZSpace.xs),
      SegmentedButton<NoteNaming>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: NoteNaming.latin, label: Text('Dó-Ré-Mi')),
          ButtonSegment(value: NoteNaming.letters, label: Text('C-D-E')),
        ],
        selected: {settings.state.noteNaming},
        onSelectionChanged: (s) => settings.setNoteNaming(s.first),
      ),
    ],
  );

  /// A cifra: C7M (brasileira) ou Cmaj7 (americana).
  Widget _chordNotationPart(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Cifra',
        style: context.zt.text.caption.copyWith(fontWeight: FontWeight.w500),
      ),
      const ZGap(ZSpace.xs),
      SegmentedButton<ChordNotation>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
            value: ChordNotation.brazilian,
            label: Text('C7M · Cm7(b5)'),
          ),
          ButtonSegment(
            value: ChordNotation.american,
            label: Text('Cmaj7 · Cm7b5'),
          ),
        ],
        selected: {settings.state.chordNotation},
        onSelectionChanged: (s) => settings.setChordNotation(s.first),
      ),
      const ZGap(ZSpace.xs),
      Text(
        'Um curso pode fixar a sua cifra; nele, esta escolha não vale.',
        style: context.zt.text.captionSmall,
      ),
    ],
  );

  /// Abrir as músicas já sem acidentes (quando a transposição está à vista).
  List<Widget> _transposeRows() => [
    const _Header('Transpor'),
    SwitchListTile(
      dense: true,
      title: const Text('Abrir as músicas já sem acidentes'),
      subtitle: const Text('Cada música pode voltar ao original na gaveta'),
      value: settings.state.transposeByDefault,
      onChanged: (v) => settings.setTransposeByDefault(v),
    ),
  ];

  /// O ritmo: a margem de tempo que o aluno tem para acertar.
  List<Widget> _rhythmRows(BuildContext context) => [
    const _Header('Ritmo'),
    _SliderRow(
      label: 'Margem do tempo (no andamento original)',
      value: settings.state.rhythmToleranceMs,
      min: kMinRhythmToleranceMs,
      max: kMaxRhythmToleranceMs,
      step: 5,
      formatValue: (v) => '±${v.round()} ms',
      onChanged: (v) => settings.setRhythmToleranceMs(v),
    ),
    Padding(
      padding: EdgeInsets.symmetric(horizontal: context.zt.space.l),
      child: Text(
        'Quanto a nota pode sair antes ou depois e ainda contar como certa. '
        'Mais devagar, a margem cresce junto: a 50%, vale o dobro.',
        style: context.zt.text.captionSmall,
      ),
    ),
  ];

  /// O aviso da repetição de compasso (um ajuste fino, dos avançados): quanto
  /// tempo o "Errou" ou o "Acertou" fica na tela.
  List<Widget> _repeatNoticeRows(BuildContext context) => [
    _SliderRow(
      label: 'Aviso de erro e acerto da repetição',
      value: settings.state.repeatNoticeSeconds,
      min: kMinRepeatNoticeSeconds,
      max: kMaxRepeatNoticeSeconds,
      step: 0.1,
      formatValue: (v) => v < 0.05
          ? 'sem aviso'
          : '${v.toStringAsFixed(1).replaceAll('.', ',')} s',
      onChanged: (v) => settings.setRepeatNoticeSeconds(v),
    ),
    Padding(
      padding: EdgeInsets.symmetric(horizontal: context.zt.space.l),
      child: Text(
        'Quanto tempo o aviso grande de "Errou" ou "Acertou" fica na tela '
        'quando você repete um compasso errado. Em 0, não aparece e a repetição '
        'começa na hora.',
        style: context.zt.text.captionSmall,
      ),
    ),
  ];

  /// A trilha de estudo: o tamanho do trecho, as etapas (na ordem que o aluno
  /// escolhe) e os andamentos.
  List<Widget> _trailRows(BuildContext context) => [
    const _Header('Trilha de estudo'),
    Padding(
      padding: EdgeInsets.symmetric(horizontal: context.zt.space.l),
      child: TrailNSelector(
        value: settings.state.trailMeasures,
        max: 20,
        onChanged: (v) => unawaited(_changeTrailN(context, settings, v)),
      ),
    ),
    Padding(
      padding: EdgeInsets.fromLTRB(
        context.zt.space.l,
        context.zt.space.s,
        context.zt.space.l,
        0,
      ),
      child: Text(
        'Etapas de cada trecho (arraste para mudar a ordem)',
        style: context.zt.text.caption,
      ),
    ),
    _phaseOrder(context),
    _speedChips(context),
  ];

  /// As etapas do trecho, arrastáveis pela alça; a caixa liga e desliga cada uma.
  Widget _phaseOrder(BuildContext context) =>
      // Arrastar pela alça muda a ordem; a caixa liga e desliga a etapa.
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (from, to) {
          final order = [...settings.state.trailPhaseOrder];
          order.insert(to, order.removeAt(from));
          settings.setTrailPhaseOrder(order);
        },
        children: [
          for (final (i, phase) in settings.state.trailPhaseOrder.indexed)
            CheckboxListTile(
              key: ValueKey(phase),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(phase.label),
              value: settings.state.trailPhases.contains(phase),
              // A última marcada não sai: a trilha precisa de alguma etapa.
              onChanged:
                  settings.state.trailPhases.length == 1 &&
                      settings.state.trailPhases.contains(phase)
                  ? null
                  : (on) => settings.setTrailPhases(
                      on == true
                          ? {...settings.state.trailPhases, phase}
                          : ({...settings.state.trailPhases}..remove(phase)),
                    ),
              secondary: ReorderableDragStartListener(
                index: i,
                child: Icon(
                  Icons.drag_handle,
                  color: context.zt.colors.inkCaption,
                ),
              ),
            ),
        ],
      );

  /// Os andamentos no ritmo que a trilha usa (o último marcado não sai).
  Widget _speedChips(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      context.zt.space.l,
      context.zt.space.s,
      context.zt.space.l,
      0,
    ),
    child: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Andamentos no ritmo', style: context.zt.text.caption),
        for (final speed in kTrailSpeeds)
          FilterChip(
            label: Text('${(speed * 100).round()}%'),
            selected: settings.state.trailSpeeds.contains(speed),
            onSelected:
                settings.state.trailSpeeds.length == 1 &&
                    settings.state.trailSpeeds.contains(speed)
                ? null
                : (on) => settings.setTrailSpeeds(
                    on
                        ? {...settings.state.trailSpeeds, speed}
                        : ({...settings.state.trailSpeeds}..remove(speed)),
                  ),
          ),
      ],
    ),
  );

  /// As cores do que o aluno vê, e o brilho em volta da nota.
  List<Widget> _colorRows() => [
    const _Header('Cores'),
    _ColorRow(
      label: 'Nota certa',
      hint: 'e a nota que soa ao ouvir',
      value: settings.state.highlightColor,
      defaultValue: kPracticeCorrectColor,
      onChanged: (c) => settings.setHighlightColor(c),
    ),
    _ColorRow(
      label: 'Nota esperada',
      hint: 'a que o app aguarda você tocar',
      value: settings.state.practicePendingColor,
      defaultValue: kPracticePendingColor,
      onChanged: (c) => settings.setPracticePendingColor(c),
    ),
    _ColorRow(
      label: 'Nota errada',
      hint: 'pisca na nota esperada mais próxima',
      value: settings.state.practiceWrongColor,
      defaultValue: kPracticeWrongColor,
      onChanged: (c) => settings.setPracticeWrongColor(c),
    ),
    _ColorRow(
      label: 'Notas do aluno',
      hint: 'as notas que você toca, na leitura pela música',
      value: settings.state.studentPartColor,
      defaultValue: kPracticeStudentColor,
      onChanged: (c) => settings.setStudentPartColor(c),
    ),
    if (showPageBar)
      _ColorRow(
        label: 'Barra de virada de página',
        hint: 'a barra que varre a página',
        value: settings.state.barColor,
        defaultValue: kDefaultBarColor,
        onChanged: (c) => settings.setBarColor(c),
      ),
    // A Web não desenha o brilho (`ScorePageView.haloSigmaScale`).
    if (!kIsWeb)
      _SliderRow(
        label: 'Brilho em volta da nota',
        value: settings.state.haloWidth,
        min: 0,
        max: 3,
        formatValue: (v) => v <= 0 ? 'desligado' : '${v.toStringAsFixed(1)}×',
        onChanged: (v) => settings.setHaloWidth(v),
      ),
  ];

  /// A ajuda: rever o tutorial, reportar um bug e a história do nome do app.
  List<Widget> _helpRows(BuildContext context) => [
    const _Header('Ajuda'),
    if (onTutorial != null)
      ListTile(
        dense: true,
        leading: const Icon(Icons.tour_outlined, size: 20),
        title: const Text('Rever o tutorial'),
        subtitle: const Text('o passeio pelos botões e telas'),
        trailing: const _RowAction('Rever'),
        onTap: onTutorial,
      ),
    if (BugReportScope.current != null) _bugReportRow(),
    ListTile(
      dense: true,
      leading: const Icon(Icons.info_outline, size: 20),
      title: const Text('Sobre o Zywny'),
      subtitle: const Text('a origem do nome e o que o app quer ser'),
      onTap: () => unawaited(
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const AboutScreen())),
      ),
    ),
  ];

  /// Reportar um bug: fecha as configurações e começa a captura da tela.
  Widget _bugReportRow() => ListTile(
    dense: true,
    leading: const Icon(Icons.bug_report_outlined, size: 20),
    title: const Text('Reportar um bug'),
    subtitle: const Text(
      'para tudo, guarda a tela e o registro e gera o arquivo para '
      'enviar (ou segure três dedos na tela)',
    ),
    trailing: const _RowAction('Reportar'),
    onTap: () {
      // Fecha as configurações primeiro: a captura é da tela onde o
      // erro aconteceu, não da lista de opções.
      onClose();
      // O atraso é de tela: o painel fecha antes da captura.
      unawaited(
        clock
            .wait(const Duration(milliseconds: 450))
            .then((_) => BugReportScope.start()),
      );
    },
  );
}

/// "Latência do som": abre o medidor e mostra a última medida do teclado. O
/// [LatencyTileCubit] guarda essa medida; com outro teclado, a chave troca o
/// cubit e ele lê a medida desse teclado.
class _LatencyMeterTile extends StatelessWidget {
  const _LatencyMeterTile({required this.devices, required this.device});

  final MidiDeviceManager devices;
  final MidiDevice device;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(device.id),
      create: (_) =>
          LatencyTileCubit(devices: devices, deviceId: device.id)..carregar(),
      child: BlocBuilder<LatencyTileCubit, LatencyTileState>(
        builder: (context, state) {
          final last = state.last;
          return ListTile(
            dense: true,
            leading: const Icon(Icons.mic_none, size: 20),
            title: const Text('Latência do som'),
            subtitle: Text(
              last == null
                  ? 'mede o atraso do som do teclado, pelo microfone'
                  : 'última medida: ${last.ms.round()} ms'
                        '${last.corrected ? '' : ' (com o microfone)'}',
            ),
            trailing: const _RowAction('Medir'),
            onTap: () => unawaited(_open(context)),
          );
        },
      ),
    );
  }

  /// Abre o medidor e, ao fechar, lê de novo a medida guardada.
  Future<void> _open(BuildContext context) async {
    final cubit = context.read<LatencyTileCubit>();
    await showLatencyMeter(context, devices: devices, device: device);
    await cubit.carregar();
  }
}

/// Ação à direita de uma linha das configurações ("Trocar", "Conectar",
/// "Ajustar"): inicial maiúscula e cor de destaque, para ler como botão. A
/// linha inteira continua sendo o alvo do toque.
class _RowAction extends StatelessWidget {
  const _RowAction(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: context.zt.text.label.copyWith(color: context.zt.colors.accent),
  );
}

/// Troca o N geral com aviso: os hinos sem N próprio recomeçam a trilha
/// (cada um é descartado ao abrir, em `_setupTrail`).
Future<void> _changeTrailN(
  BuildContext context,
  SettingsCubit settings,
  int value,
) async {
  if (value == settings.state.trailMeasures) return;
  final term = LibraryTermScope.of(context);
  final ok = await confirmTrailReset(
    context,
    title: 'Mudar o tamanho dos trechos?',
    message:
        '${term.os[0].toUpperCase()}${term.os.substring(1)} ${term.plural} '
        'que usam o padrão recomeçam a trilha do começo.',
    confirmLabel: 'Mudar',
  );
  if (!ok) return;
  settings.setTrailMeasures(value);
}

/// As configurações gerais abertas pela biblioteca, em tela cheia: sem
/// partitura aberta não há motor de áudio, então trocar o soundfont aqui só
/// o guarda (a próxima partitura já abre com ele).
class GeneralSettingsScreen extends StatelessWidget {
  const GeneralSettingsScreen({
    super.key,
    required this.settings,
    required this.midiDeviceManager,
    required this.clock,
    this.soundFonts = const SoundFontStore(),
    this.libraryStore,
    this.pickLibraryFile = pickLibraryBytes,
    this.installLibrary,
    this.coursesSection,
    this.onTutorial,
    this.authStore,
    this.showTrail = true,
    this.showTranspose = true,
    this.showPageBar = true,
  });

  final SettingsCubit settings;
  final MidiDeviceManager midiDeviceManager;

  /// O relógio do app (CT05f), repassado ao painel (o atraso de "Reportar um bug").
  final AppClock clock;
  final SoundFontStore soundFonts;

  /// As bibliotecas instaladas (a seção Bibliotecas); `null` não mostra a
  /// seção.
  final LibraryCubit? libraryStore;
  final Future<Uint8List?> Function() pickLibraryFile;

  /// Como o app instala uma biblioteca pela seção Bibliotecas; `null` usa o
  /// instalador padrão (`installLibraryFromFile`).
  final Future<void> Function(BuildContext context)? installLibrary;

  /// A seção Cursos (I04): o app a monta com o próprio instalador de cursos;
  /// `null` não mostra a seção. Só o aprendizado tem cursos.
  final Widget Function(BuildContext context)? coursesSection;

  /// "Rever o tutorial": a `LibraryScreen` fecha esta tela e mostra o passeio
  /// da biblioteca; `null` esconde o item.
  final VoidCallback? onTutorial;

  /// A sessão conectada (D02): com ela, a tela mostra a seção "Conta".
  final AuthStore? authStore;

  /// Mostra a Trilha de estudo (ver [GeneralSettingsPanel.showTrail]).
  final bool showTrail;

  /// Mostra o Transpor e a barra de virada (ver [GeneralSettingsPanel]).
  final bool showTranspose;
  final bool showPageBar;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GeneralSettingsCubit(
        soundFonts: soundFonts,
        pickSoundFont: pickSoundFontBytes,
      )..atualizar(),
      child: BlocListener<GeneralSettingsCubit, GeneralSettingsState>(
        // Uma falha ao trocar o timbre vira SnackBar. O contador faz o aviso
        // sair também quando a mensagem é a mesma da vez anterior.
        listenWhen: (antes, depois) => antes.errors != depois.errors,
        listener: (context, state) {
          final aviso = SnackBar(content: Text(state.soundFontError ?? ''));
          ScaffoldMessenger.of(context).showSnackBar(aviso);
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: EdgeInsets.all(context.zt.space.s),
                  child: _painel(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// O painel. Só o timbre próprio (um bool) vem do cubit: a tela refaz o
  /// painel quando ele muda, e o resto ele lê do próprio `settings`.
  Widget _painel() =>
      BlocSelector<GeneralSettingsCubit, GeneralSettingsState, bool>(
        selector: (state) => state.customSoundFont,
        builder: (context, custom) => GeneralSettingsPanel(
          settings: settings,
          midiDeviceManager: midiDeviceManager,
          clock: clock,
          customSoundFont: custom,
          onChooseSoundFont: () =>
              unawaited(context.read<GeneralSettingsCubit>().escolherTimbre()),
          onResetSoundFont: () =>
              unawaited(context.read<GeneralSettingsCubit>().voltarAoPadrao()),
          onClose: () => Navigator.of(context).pop(),
          onTutorial: onTutorial,
          authStore: authStore,
          showTrail: showTrail,
          showTranspose: showTranspose,
          showPageBar: showPageBar,
          libraries: libraryStore == null
              ? null
              : LibrariesSection(
                  store: libraryStore!,
                  onInstall: () => unawaited(_installLibrary(context)),
                ),
          courses: coursesSection?.call(context),
        ),
      );

  /// Instala uma biblioteca pela seção Bibliotecas; a lista acompanha sozinha
  /// (o store avisa quem escuta).
  Future<void> _installLibrary(BuildContext context) async {
    final install = installLibrary;
    if (install != null) return install(context);
    await installLibraryFromFile(context, libraryStore!, pick: pickLibraryFile);
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

/// Uma cor das configurações: o nome, para que serve e a amostra; o toque
/// abre o seletor ([showColorPicker]).
class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.defaultValue,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final Color value;
  final Color defaultValue;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label),
      subtitle: Text(hint),
      trailing: Container(
        width: 44,
        height: 28,
        decoration: BoxDecoration(
          color: value,
          borderRadius: BorderRadius.circular(context.zt.radius.s),
          border: Border.all(color: context.zt.colors.border),
        ),
      ),
      onTap: () async {
        final picked = await showColorPicker(
          context,
          title: label,
          initial: value,
          defaultColor: defaultValue,
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// A generic labelled slider for a setting that isn't a Verovio option (so
/// doesn't fit [LayoutOption]/[_OptionRow]) and applies immediately — no
/// `onCommit`/render step.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.formatValue,
    required this.onChanged,
    this.step = 0.1,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final String Function(double value) formatValue;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: style)),
              Text(formatValue(value), style: style),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: ((max - min) / step).round(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
