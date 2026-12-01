import 'package:crm_task_manager/screens/chess_grid/models/chess_grid_models.dart';
import 'package:crm_task_manager/screens/chess_grid/widgets/work_schedule_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Apartment _apt({int rooms = 2, double price = 50000, double area = 50, ApartmentStatus status = ApartmentStatus.available}) =>
    Apartment(
      id: 1,
      number: '1',
      status: status,
      type: '',
      rooms: rooms,
      totalArea: area,
      livingArea: 0,
      kitchenArea: 0,
      pricePerSqm: 0,
      totalPrice: price,
      currency: 'USD',
      floor: 1,
      entrance: 1,
      buildingKey: 'b',
      buildingName: 'B',
    );

ParkingSpot _spot({double price = 5000, ApartmentStatus status = ApartmentStatus.available}) => ParkingSpot(
      id: 1,
      complexId: 1,
      number: 'P1',
      type: 'подземная',
      buildingKey: 'b',
      price: price,
      area: 15,
      status: status,
    );

void main() {
  group('ChessGridFilter', () {
    test('границу цены можно сбросить', () {
      const f = ChessGridFilter(minPrice: 50000);
      expect(f.copyWith(clearMinPrice: true).minPrice, isNull);
      expect(f.copyWith().minPrice, 50000);
    });

    test('«4+ комнаты» включает 5 и больше', () {
      const f = ChessGridFilter(rooms: {4});
      expect(f.matches(_apt(rooms: 4)), isTrue);
      expect(f.matches(_apt(rooms: 6)), isTrue);
      expect(f.matches(_apt(rooms: 3)), isFalse);
    });

    test('«2 комнаты» — ровно 2', () {
      const f = ChessGridFilter(rooms: {2});
      expect(f.matches(_apt(rooms: 2)), isTrue);
      expect(f.matches(_apt(rooms: 5)), isFalse);
    });

    test('пустой набор статусов = все статусы и фильтр по умолчанию', () {
      const f = ChessGridFilter();
      expect(f.isDefault, isTrue);
      expect(f.matches(_apt(status: ApartmentStatus.sold)), isTrue);
    });

    test('парковка подчиняется цене и статусу, но скрыта при фильтре по комнатам', () {
      expect(const ChessGridFilter(maxPrice: 1000).matchesParking(_spot(price: 5000)), isFalse);
      expect(const ChessGridFilter(statuses: {ApartmentStatus.sold}).matchesParking(_spot()), isFalse);
      expect(const ChessGridFilter(rooms: {2}).matchesParking(_spot()), isFalse);
      expect(const ChessGridFilter().matchesParking(_spot()), isTrue);
    });
  });

  group('График работы', () {
    test('разбор и обратная сборка совпадают', () {
      const text = 'Пн–Пт: 09:00 – 18:00, Сб: 10:00 – 16:00';
      final days = parseScheduleSummary(text)!;
      expect(days[5].isWorking, isTrue);
      expect(days[5].timeFrom, const TimeOfDay(hour: 10, minute: 0));
      expect(days[6].isWorking, isFalse);
      expect(formatScheduleSummary(days), text);
    });

    test('Пн–Вс и «Выходной»', () {
      expect(parseScheduleSummary('Пн–Вс: 08:00 – 20:00')!.every((d) => d.isWorking), isTrue);
      expect(parseScheduleSummary('Выходной')!.every((d) => !d.isWorking), isTrue);
    });

    test('строка только со временем — Пн–Пт с этим временем', () {
      final days = parseScheduleSummary('10:00 – 19:00')!;
      expect(formatScheduleSummary(days), 'Пн–Пт: 10:00 – 19:00');
    });

    test('мусор → null', () {
      expect(parseScheduleSummary(''), isNull);
      expect(parseScheduleSummary('круглосуточно'), isNull);
    });

    test('окончание раньше начала — ошибка', () {
      final days = createDefaultDays(
        defaultFrom: const TimeOfDay(hour: 18, minute: 0),
        defaultTo: const TimeOfDay(hour: 9, minute: 0),
      );
      expect(firstInvalidScheduleDay(days), isNotNull);
      expect(firstInvalidScheduleDay(createDefaultDays()), isNull);
    });
  });
}
