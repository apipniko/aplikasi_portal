const portalWeekdays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];

String portalWeekdayName(int weekday) =>
    weekday >= 1 && weekday <= portalWeekdays.length
    ? portalWeekdays[weekday - 1]
    : 'Senin';
