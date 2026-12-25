import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chequeen/core/models.dart';
import 'package:chequeen/core/theme.dart';

class CellRules {
  const CellRules._();

  static bool attacks(
    int fr,
    int fc,
    PieceType type,
    int tr,
    int tc,
    List<List<CellState>> board,
    List<List<bool>> walls,
  ) {
    if (fr == tr && fc == tc) return false;
    final dr = tr - fr;
    final dc = tc - fc;
    final adr = dr.abs();
    final adc = dc.abs();

    switch (type) {
      case PieceType.king:
        return adr <= 1 && adc <= 1;
      case PieceType.knight:
        return (adr == 2 && adc == 1) || (adr == 1 && adc == 2);
      case PieceType.rook:
        if (dr != 0 && dc != 0) return false;
      case PieceType.bishop:
        if (adr != adc) return false;
      case PieceType.queen:
        if (dr != 0 && dc != 0 && adr != adc) return false;
    }

    final sr = dr.sign;
    final sc = dc.sign;
    var r = fr + sr;
    var c = fc + sc;
    while (r != tr || c != tc) {
      if (walls[r][c] || pieceTypeOf(board[r][c]) != null) return false;
      r += sr;
      c += sc;
    }
    return true;
  }

  static List<(int, int, PieceType)> _pieces(
    List<List<CellState>> board,
    GameLevel level,
  ) {
    final pieces = <(int, int, PieceType)>[];
    for (int r = 0; r < level.gridSize; r++) {
      for (int c = 0; c < level.gridSize; c++) {
        final type = pieceTypeOf(board[r][c]);
        if (type != null) pieces.add((r, c, type));
      }
    }
    return pieces;
  }

  static List<List<bool>> computeConflicts(
    List<List<CellState>> board,
    GameLevel level,
  ) {
    final n = level.gridSize;
    final conflicts = List.generate(n, (_) => List<bool>.filled(n, false));
    final pieces = _pieces(board, level);

    for (int a = 0; a < pieces.length; a++) {
      for (int b = a + 1; b < pieces.length; b++) {
        final p1 = pieces[a];
        final p2 = pieces[b];
        final sameRegion =
            level.colorRegions[p1.$1][p1.$2] >= 0 &&
            level.colorRegions[p1.$1][p1.$2] ==
                level.colorRegions[p2.$1][p2.$2];
        final hit =
            sameRegion ||
            attacks(p1.$1, p1.$2, p1.$3, p2.$1, p2.$2, board, level.walls) ||
            attacks(p2.$1, p2.$2, p2.$3, p1.$1, p1.$2, board, level.walls);
        if (hit) {
          conflicts[p1.$1][p1.$2] = true;
          conflicts[p2.$1][p2.$2] = true;
        }
      }
    }
    return conflicts;
  }

  static bool isCellBlocked(
    int r,
    int c,
    List<List<CellState>> board,
    GameLevel level,
  ) {
    if (board[r][c] != CellState.empty) return false;
    if (level.isWall(r, c)) return false;
    final region = level.colorRegions[r][c];
    if (region < 0) return false;
    if (_regionHasCorrectPiece(region, board, level)) return true;
    final type = level.pieceTypeByRegion[region];

    for (final p in _pieces(board, level)) {
      if (attacks(r, c, type, p.$1, p.$2, board, level.walls) ||
          attacks(p.$1, p.$2, p.$3, r, c, board, level.walls)) {
        return true;
      }
    }
    return false;
  }

  static List<List<bool>> computeBlockedGrid(
    List<List<CellState>> board,
    GameLevel level,
  ) {
    final n = level.gridSize;
    final blocked = List.generate(n, (_) => List<bool>.filled(n, false));
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        blocked[r][c] = isCellBlocked(r, c, board, level);
      }
    }
    return blocked;
  }

  static bool _regionHasCorrectPiece(
    int region,
    List<List<CellState>> board,
    GameLevel level,
  ) {
    final type = level.pieceTypeByRegion[region];
    for (int r = 0; r < level.gridSize; r++) {
      for (int c = 0; c < level.gridSize; c++) {
        if (level.colorRegions[r][c] != region) continue;
        if (pieceTypeOf(board[r][c]) == type) return true;
      }
    }
    return false;
  }

  static bool isComplete(List<List<CellState>> board, GameLevel level) {
    final counts = List<int>.filled(level.regionCount, 0);
    for (int r = 0; r < level.gridSize; r++) {
      for (int c = 0; c < level.gridSize; c++) {
        final type = pieceTypeOf(board[r][c]);
        if (type == null) continue;
        final region = level.colorRegions[r][c];
        if (region < 0 || region >= level.regionCount) return false;
        if (level.pieceTypeByRegion[region] != type) return false;
        counts[region]++;
      }
    }
    for (final count in counts) {
      if (count != 1) return false;
    }
    for (final row in computeConflicts(board, level)) {
      for (final cell in row) {
        if (cell) return false;
      }
    }
    return true;
  }
}

class LevelGenerator {
  final Map<int, GameLevel> _cache = {};
  final Set<int> _generating = {};

  static const int _maxAttempts = 300;
  static const int _maxNodes = 300000;
  static const int _maxPlacementVisits = 100000;

  GameLevel generate(int levelNumber) {
    GameLevel level;
    if (_cache.containsKey(levelNumber)) {
      level = _cache.remove(levelNumber)!;
    } else {
      level = _generateInternal(levelNumber);
    }
    _generating.remove(levelNumber);
    _pregenerateNext(levelNumber + 1);
    return level;
  }

  Future<GameLevel> generateAsync(int levelNumber) async {
    GameLevel level;
    if (_cache.containsKey(levelNumber)) {
      level = _cache.remove(levelNumber)!;
    } else {
      level = await compute(_isolateGenerate, levelNumber);
    }
    _generating.remove(levelNumber);
    _pregenerateNext(levelNumber + 1);
    return level;
  }

  void pregenerateAround(int currentLevel, {int range = 1}) {
    for (int i = 0; i <= range; i++) {
      final levelNumber = currentLevel + i;
      if (levelNumber < 1) continue;
      if (!_cache.containsKey(levelNumber) &&
          !_generating.contains(levelNumber)) {
        _generating.add(levelNumber);
        compute(_isolateGenerate, levelNumber)
            .then((level) {
              _cache[levelNumber] = level;
              _generating.remove(levelNumber);
            })
            .catchError((_) {
              _generating.remove(levelNumber);
            });
      }
    }
  }

  void _pregenerateNext(int startLevel) {
    pregenerateAround(startLevel, range: 1);
  }

  static GameLevel _isolateGenerate(int levelNumber) {
    return LevelGenerator()._generateInternal(levelNumber);
  }

  static GameLevel _isolateGenerateRandom(Map<String, int> params) {
    return LevelGenerator().generateRandom(
      gridSize: params['gridSize']!,
      seed: params['seed']!,
    );
  }

  Future<GameLevel> generateRandomAsync({
    required int gridSize,
    required int seed,
  }) {
    return compute(_isolateGenerateRandom, {
      'gridSize': gridSize,
      'seed': seed,
    });
  }

  GameLevel generateRandom({required int gridSize, required int seed}) {
    final random = Random(seed);
    final n = gridSize.clamp(4, 8);
    final wallCount = n >= 7 ? 3 : (n >= 5 ? 2 : 0);
    final pool = List<PieceType>.of(PieceType.values);
    final level = _attempt(n, pool, wallCount, random);
    if (level != null) {
      return level.copyWithLevel(-1);
    }
    return _generateRelaxed(-1, n, random);
  }

  int _gridSizeFor(int level) {
    if (level <= 6) return 4;
    if (level <= 20) return 5;
    if (level <= 45) return 6;
    if (level <= 80) return 7;
    return 8;
  }

  List<PieceType> _poolFor(int level) {
    final pool = <PieceType>[PieceType.rook];
    if (level >= 5) pool.add(PieceType.bishop);
    if (level >= 15) pool.add(PieceType.king);
    if (level >= 20) pool.add(PieceType.knight);
    if (level >= 25) pool.add(PieceType.queen);
    return pool;
  }

  int _wallCountFor(int level, int n) {
    if (level < 10) return 0;
    return min(1 + (level - 10) ~/ 12, n - 1);
  }

  GameLevel _generateInternal(int levelNumber) {
    final random = Random((levelNumber * 2654435761) & 0x7fffffff);
    final n = _gridSizeFor(levelNumber);
    final pool = _poolFor(levelNumber);
    final wallCount = _wallCountFor(levelNumber, n);

    final level = _attempt(n, pool, wallCount, random);
    if (level != null) return level.copyWithLevel(levelNumber);
    return _generateRelaxed(levelNumber, n, random);
  }

  GameLevel? _attempt(
    int n,
    List<PieceType> pool,
    int wallCount,
    Random random,
  ) {
    GameLevel? lastValid;
    for (int attempt = 0; attempt < _maxAttempts; attempt++) {
      final walls = _makeWalls(n, wallCount, random);
      final types = _assignTypes(n, pool, random);
      final placement = _findPlacement(n, walls, types, random);
      if (placement == null) continue;
      final regions = _growRegions(n, walls, placement, random);
      if (regions == null) continue;

      final colors = _pickColors(n, random, n, regions);
      final candidate = GameLevel(
        levelNumber: 0,
        gridSize: n,
        colorRegions: regions,
        regionColors: colors,
        pieceTypeByRegion: types,
        solution: placement,
        walls: walls,
      );
      lastValid = candidate;

      final solutions = _countSolutions(n, walls, regions, types, random, 2);
      if (solutions == 1) return candidate;
      if (solutions > 1) {
        final unique = _tryMakeUnique(candidate, random);
        if (unique != null) return unique;
      }
    }
    return lastValid;
  }

  GameLevel? _tryMakeUnique(GameLevel level, Random random) {
    final n = level.gridSize;
    final regions = level.colorRegions.map(List<int>.from).toList();
    final walls = level.walls.map(List<bool>.from).toList();
    final referenceCells = level.solution.toSet();

    for (int iteration = 0; iteration < 200; iteration++) {
      final search = _findAlternative(
        n,
        walls,
        regions,
        level.pieceTypeByRegion,
        level.solution,
        random,
      );
      final alternative = search.$1;
      if (alternative == null) {
        if (search.$2) return null;
        return GameLevel(
          levelNumber: level.levelNumber,
          gridSize: n,
          colorRegions: regions,
          regionColors: level.regionColors,
          pieceTypeByRegion: level.pieceTypeByRegion,
          solution: level.solution,
          walls: walls,
        );
      }

      final diff = <(int, int)>[];
      for (int region = 0; region < level.regionCount; region++) {
        if (alternative[region] != level.solution[region]) {
          diff.add(alternative[region]);
        }
      }
      diff.shuffle(random);

      var mutated = false;
      for (final cell in diff) {
        if (referenceCells.contains(cell)) continue;
        final current = regions[cell.$1][cell.$2];
        final neighbors = <(int, int)>[];
        for (final d in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
          final nr = cell.$1 + d.$1;
          final nc = cell.$2 + d.$2;
          if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
          final other = regions[nr][nc];
          if (other < 0 || other == current) continue;
          neighbors.add((nr, nc));
        }
        neighbors.shuffle(random);
        for (final neighbor in neighbors) {
          if (!_regionConnectedWithoutCell(
            n,
            regions,
            current,
            cell.$1,
            cell.$2,
            level.solution,
          )) {
            continue;
          }
          regions[cell.$1][cell.$2] = regions[neighbor.$1][neighbor.$2];
          mutated = true;
          break;
        }
        if (mutated) break;
      }

      if (!mutated) {
        for (final cell in diff) {
          if (referenceCells.contains(cell)) continue;
          final region = regions[cell.$1][cell.$2];
          if (region < 0) continue;
          if (!_regionConnectedWithoutCell(
            n,
            regions,
            region,
            cell.$1,
            cell.$2,
            level.solution,
          )) {
            continue;
          }
          regions[cell.$1][cell.$2] = -1;
          walls[cell.$1][cell.$2] = true;
          mutated = true;
          break;
        }
      }

      if (!mutated) return null;
    }
    return null;
  }

  (List<(int, int)>?, bool) _findAlternative(
    int n,
    List<List<bool>> walls,
    List<List<int>> regions,
    List<PieceType> types,
    List<(int, int)> reference,
    Random random,
  ) {
    final regionCells = List.generate(types.length, (_) => <(int, int)>[]);
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        final region = regions[r][c];
        if (region >= 0) regionCells[region].add((r, c));
      }
    }
    final order = List<int>.generate(types.length, (i) => i)
      ..sort((a, b) => regionCells[a].length.compareTo(regionCells[b].length));
    final board = List.generate(
      n,
      (_) => List<CellState>.filled(n, CellState.empty),
    );
    final current = List<(int, int)>.filled(types.length, (0, 0));
    List<(int, int)>? alternative;
    var nodes = 0;
    var timedOut = false;

    bool solve(int idx, bool diverged) {
      if (alternative != null) return true;
      if (nodes++ > _maxNodes) {
        timedOut = true;
        return true;
      }
      if (idx == order.length) {
        if (diverged) alternative = List<(int, int)>.of(current);
        return alternative != null;
      }
      final region = order[idx];
      final type = types[region];
      for (final cell in regionCells[region]) {
        if (board[cell.$1][cell.$2] != CellState.empty) continue;
        if (_conflictsWith(cell.$1, cell.$2, type, board, walls)) continue;
        board[cell.$1][cell.$2] = cellStateOf(type);
        current[region] = cell;
        final done = solve(idx + 1, diverged || cell != reference[region]);
        board[cell.$1][cell.$2] = CellState.empty;
        if (done) return true;
      }
      return false;
    }

    solve(0, false);
    return (alternative, timedOut);
  }

  bool _regionConnectedWithoutCell(
    int n,
    List<List<int>> regions,
    int region,
    int removeR,
    int removeC,
    List<(int, int)> solution,
  ) {
    final total = <(int, int)>[];
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (regions[r][c] == region && !(r == removeR && c == removeC)) {
          total.add((r, c));
        }
      }
    }
    if (total.isEmpty) return false;
    final start = solution[region];
    if (start.$1 == removeR && start.$2 == removeC) return false;
    final visited = <(int, int)>{start};
    final queue = <(int, int)>[start];
    while (queue.isNotEmpty) {
      final cell = queue.removeLast();
      for (final d in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final nr = cell.$1 + d.$1;
        final nc = cell.$2 + d.$2;
        if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
        if (regions[nr][nc] != region) continue;
        if (nr == removeR && nc == removeC) continue;
        if (visited.add((nr, nc))) queue.add((nr, nc));
      }
    }
    return visited.length == total.length;
  }

  GameLevel _generateRelaxed(int levelNumber, int n, Random random) {
    final level = _attempt(n, const [PieceType.rook], 0, random);
    if (level != null) return level.copyWithLevel(levelNumber);
    final pool = List<PieceType>.of(PieceType.values);
    return _attempt(4, pool, 0, random)?.copyWithLevel(levelNumber) ??
        _hardFallback(levelNumber);
  }

  GameLevel _hardFallback(int levelNumber) {
    const n = 4;
    final regions = List.generate(
      n,
      (r) =>
          List.generate(n, (c) => (r < 2 ? (c < 2 ? 0 : 1) : (c < 2 ? 2 : 3))),
    );
    return GameLevel(
      levelNumber: levelNumber,
      gridSize: n,
      colorRegions: regions,
      regionColors: _pickColors(n, Random(1), n, regions),
      pieceTypeByRegion: const [
        PieceType.king,
        PieceType.king,
        PieceType.king,
        PieceType.king,
      ],
      solution: const [(0, 0), (0, 2), (3, 0), (3, 2)],
      walls: List.generate(n, (_) => List<bool>.filled(n, false)),
    );
  }

  List<List<bool>> _makeWalls(int n, int count, Random random) {
    final walls = List.generate(n, (_) => List<bool>.filled(n, false));
    final cells = <int>[];
    for (int i = 0; i < n * n; i++) {
      cells.add(i);
    }
    cells.shuffle(random);
    final wallCount = count.clamp(0, n * n - n);
    for (int i = 0; i < wallCount; i++) {
      walls[cells[i] ~/ n][cells[i] % n] = true;
    }
    return walls;
  }

  List<PieceType> _assignTypes(int n, List<PieceType> pool, Random random) {
    final available = List<PieceType>.of(pool)..shuffle(random);
    final chosen = <PieceType>[];
    if (available.length >= n) {
      chosen.addAll(available.take(n));
    } else {
      chosen.addAll(available);
      while (chosen.length < n) {
        chosen.add(pool[random.nextInt(pool.length)]);
      }
    }
    chosen.shuffle(random);
    return chosen;
  }

  List<(int, int)>? _findPlacement(
    int n,
    List<List<bool>> walls,
    List<PieceType> types,
    Random random,
  ) {
    final board = List.generate(
      n,
      (_) => List<CellState>.filled(n, CellState.empty),
    );
    final solution = List<(int, int)>.filled(n, (0, 0));
    final cells = <(int, int)>[];
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (!walls[r][c]) cells.add((r, c));
      }
    }
    cells.shuffle(random);
    final order = List<int>.generate(n, (i) => i)
      ..sort((a, b) => types[a].index.compareTo(types[b].index));

    int visits = 0;

    bool solve(int idx) {
      if (idx == order.length) return true;
      if (visits++ > _maxPlacementVisits) return false;
      final pieceIndex = order[idx];
      final type = types[pieceIndex];
      for (final cell in cells) {
        final r = cell.$1;
        final c = cell.$2;
        if (board[r][c] != CellState.empty) continue;
        if (_conflictsWith(r, c, type, board, walls)) continue;
        board[r][c] = cellStateOf(type);
        solution[pieceIndex] = (r, c);
        if (solve(idx + 1)) return true;
        board[r][c] = CellState.empty;
      }
      return false;
    }

    if (!solve(0)) return null;
    return solution;
  }

  bool _conflictsWith(
    int r,
    int c,
    PieceType type,
    List<List<CellState>> board,
    List<List<bool>> walls,
  ) {
    for (int i = 0; i < board.length; i++) {
      for (int j = 0; j < board.length; j++) {
        final other = pieceTypeOf(board[i][j]);
        if (other == null) continue;
        if (CellRules.attacks(r, c, type, i, j, board, walls) ||
            CellRules.attacks(i, j, other, r, c, board, walls)) {
          return true;
        }
      }
    }
    return false;
  }

  List<List<int>>? _growRegions(
    int n,
    List<List<bool>> walls,
    List<(int, int)> seeds,
    Random random,
  ) {
    final regions = List.generate(n, (_) => List<int>.filled(n, -1));
    var unassigned = 0;
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (!walls[r][c]) unassigned++;
      }
    }
    final frontier = <(int, int, int)>[];
    final sizes = List<int>.filled(n, 0);
    for (int i = 0; i < seeds.length; i++) {
      final r = seeds[i].$1;
      final c = seeds[i].$2;
      regions[r][c] = i;
      sizes[i]++;
      unassigned--;
      frontier.add((r, c, i));
    }

    while (unassigned > 0) {
      if (frontier.isEmpty) return null;
      var minSize = 1 << 30;
      for (final entry in frontier) {
        if (sizes[entry.$3] < minSize) minSize = sizes[entry.$3];
      }
      final smallest = <int>[];
      for (int i = 0; i < frontier.length; i++) {
        if (sizes[frontier[i].$3] == minSize) smallest.add(i);
      }
      final index = smallest[random.nextInt(smallest.length)];
      final current = frontier[index];
      final candidates = <(int, int)>[];
      for (final d in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final nr = current.$1 + d.$1;
        final nc = current.$2 + d.$2;
        if (nr < 0 || nr >= n || nc < 0 || nc >= n) continue;
        if (walls[nr][nc] || regions[nr][nc] != -1) continue;
        candidates.add((nr, nc));
      }
      if (candidates.isEmpty) {
        frontier.removeAt(index);
        continue;
      }
      final pick = candidates[random.nextInt(candidates.length)];
      regions[pick.$1][pick.$2] = current.$3;
      sizes[current.$3]++;
      frontier.add((pick.$1, pick.$2, current.$3));
      unassigned--;
    }
    return regions;
  }

  int _countSolutions(
    int n,
    List<List<bool>> walls,
    List<List<int>> regions,
    List<PieceType> types,
    Random random,
    int limit,
  ) {
    final regionCells = List.generate(types.length, (_) => <(int, int)>[]);
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        final region = regions[r][c];
        if (region >= 0) regionCells[region].add((r, c));
      }
    }
    for (final cells in regionCells) {
      cells.shuffle(random);
    }
    final order = List<int>.generate(types.length, (i) => i)
      ..sort((a, b) => regionCells[a].length.compareTo(regionCells[b].length));

    final board = List.generate(
      n,
      (_) => List<CellState>.filled(n, CellState.empty),
    );
    var count = 0;
    var nodes = 0;

    bool solve(int idx) {
      if (count >= limit) return true;
      if (nodes++ > _maxNodes) {
        count = -1;
        return true;
      }
      if (idx == order.length) {
        count++;
        return count >= limit;
      }
      final region = order[idx];
      final type = types[region];
      for (final cell in regionCells[region]) {
        final r = cell.$1;
        final c = cell.$2;
        if (board[r][c] != CellState.empty) continue;
        if (_conflictsWith(r, c, type, board, walls)) continue;
        board[r][c] = cellStateOf(type);
        final done = solve(idx + 1);
        board[r][c] = CellState.empty;
        if (done) return true;
      }
      return false;
    }

    solve(0);
    return count;
  }

  List<Color> _pickColors(
    int count,
    Random random,
    int n,
    List<List<int>> regions,
  ) {
    final available = List<Color>.of(AppColors.regionPalette);
    final chosen = List<Color>.generate(
      count,
      (i) => available[i % available.length],
    );
    final adjacency = List.generate(count, (_) => <int>{});
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        final region = regions[r][c];
        if (region < 0) continue;
        if (r + 1 < n) {
          final below = regions[r + 1][c];
          if (below >= 0 && below != region) {
            adjacency[region].add(below);
            adjacency[below].add(region);
          }
        }
        if (c + 1 < n) {
          final right = regions[r][c + 1];
          if (right >= 0 && right != region) {
            adjacency[region].add(right);
            adjacency[right].add(region);
          }
        }
      }
    }

    double distance(Color a, Color b) {
      final dr = a.r * 255.0 - b.r * 255.0;
      final dg = a.g * 255.0 - b.g * 255.0;
      final db = a.b * 255.0 - b.b * 255.0;
      return sqrt(dr * dr + dg * dg + db * db);
    }

    double score(List<Color> assignment) {
      var minDistance = double.infinity;
      for (int i = 0; i < count; i++) {
        for (final j in adjacency[i]) {
          final d = distance(assignment[i], assignment[j]);
          if (d < minDistance) minDistance = d;
        }
      }
      return minDistance;
    }

    var best = List<Color>.of(chosen);
    var bestScore = score(best);
    var improved = true;
    while (improved) {
      improved = false;
      for (int i = 0; i < count; i++) {
        for (int j = i + 1; j < count; j++) {
          final test = List<Color>.of(best);
          final temp = test[i];
          test[i] = test[j];
          test[j] = temp;
          final testScore = score(test);
          if (testScore > bestScore) {
            bestScore = testScore;
            best = test;
            improved = true;
          }
        }
      }
    }
    return best;
  }
}

extension on GameLevel {
  GameLevel copyWithLevel(int levelNumber) {
    return GameLevel(
      levelNumber: levelNumber,
      gridSize: gridSize,
      colorRegions: colorRegions,
      regionColors: regionColors,
      pieceTypeByRegion: pieceTypeByRegion,
      solution: solution,
      walls: walls,
    );
  }
}
