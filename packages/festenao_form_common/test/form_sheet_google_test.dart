import 'dart:convert';

import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/festenao_form_gsheet.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tekartik_gsheet_api_utils/gsheet.dart';
import 'package:test/test.dart';

void main() {
  group('sheet on Google', () {
    test('the time in the zone of the spreadsheet', () {
      var winter = DateTime.utc(2027, 1, 14, 9, 5, 3);
      var summer = DateTime.utc(2027, 7, 14, 9, 5, 3);
      expect(
        formSheetTimeText(winter, timeZone: 'Europe/Paris'),
        '2027-01-14 10:05:03',
      );
      expect(
        formSheetTimeText(summer, timeZone: 'Europe/Paris'),
        '2027-07-14 11:05:03',
      );
      expect(
        formSheetTimeText(summer, timeZone: 'America/New_York'),
        '2027-07-14 05:05:03',
      );
      // Zones the tz database keeps as links to another one.
      for (var (timeZone, expected) in [
        ('Europe/Luxembourg', '2027-07-14 11:05:03'),
        ('Europe/Monaco', '2027-07-14 11:05:03'),
        ('Europe/Amsterdam', '2027-07-14 11:05:03'),
        ('America/Guadeloupe', '2027-07-14 05:05:03'),
        ('Indian/Reunion', '2027-07-14 13:05:03'),
        ('Asia/Calcutta', '2027-07-14 14:35:03'),
      ]) {
        expect(
          formSheetTimeText(summer, timeZone: timeZone),
          expected,
          reason: timeZone,
        );
      }
      // Unknown or none: UTC.
      expect(
        formSheetTimeText(summer, timeZone: 'Mars/Olympus'),
        '2027-07-14 09:05:03',
      );
      expect(formSheetTimeText(summer), '2027-07-14 09:05:03');
    });

    FormSheetServiceGoogle service(int status) => FormSheetServiceGoogle(
      client: GSheetClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode(
              status == 200
                  ? {
                      'properties': {
                        'title': 'Trajets',
                        'timeZone': 'Europe/Paris',
                      },
                      'sheets': [
                        {
                          'properties': {'sheetId': 0, 'title': 'Feuille 1'},
                        },
                      ],
                    }
                  : {
                      'error': {'code': status, 'message': 'refused'},
                    },
            ),
            status,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
      shareWith: () async => 'forms@server.test',
    );

    test('the spreadsheet read', () async {
      var info = await service(200).getSpreadsheet('s1');
      expect(info.title, 'Trajets');
      expect(info.timeZone, 'Europe/Paris');
      expect(info.tabs, ['Feuille 1']);
      expect(await service(200).shareWith, 'forms@server.test');
    });

    test('the failures of Google as codes of the api', () async {
      for (var (status, code) in [
        (403, FormSheetException.permissionDenied),
        (404, FormSheetException.notFound),
        (429, FormSheetException.unavailable),
        (500, FormSheetException.unavailable),
      ]) {
        try {
          await service(status).appendRows('s1', 'Réponses', [
            ['a'],
          ]);
          fail('should fail');
        } on FormSheetException catch (e) {
          expect(e.code, code, reason: '$status');
          expect(e.message, contains('s1'));
        }
      }
    });

    test('outside Google Cloud: unavailable, no address', () async {
      var sheets = FormSheetServiceGoogle.metadataServer(
        baseClient: MockClient(
          (request) async => throw http.ClientException('no metadata server'),
        ),
      );
      expect(await sheets.shareWith, isNull);
      try {
        await sheets.getSpreadsheet('s1');
        fail('should fail');
      } on FormSheetException catch (e) {
        expect(e.code, FormSheetException.unavailable);
      }
    });
  });
}
