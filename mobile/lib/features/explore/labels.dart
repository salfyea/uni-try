import '../../models/enums.dart';
import '../../models/session.dart';

const kindLabels = {
  ActivityKind.sprint: 'Sprint',
  ActivityKind.meetup: 'Kumpul Rutin',
};
const campusLabels = {
  Campus.ganesha: 'Ganesha',
  Campus.jatinangor: 'Jatinangor',
  Campus.cirebon: 'Cirebon',
};
const levelLabels = {
  ActivityLevel.beginner: 'Pemula',
  ActivityLevel.all: 'Semua level',
  ActivityLevel.intermediate: 'Menengah',
};
const organizerTypeLabels = {
  OrganizerType.ukm: 'UKM',
  OrganizerType.community: 'Komunitas',
};

String seatStatus(Session s) => s.isCancelled
    ? 'Dibatalkan (${s.cancelReason ?? '-'})'
    : s.isUnlimited
    ? 'Tanpa batas kuota'
    : s.isFull
    ? 'Penuh'
    : 'Sisa ${s.remaining} kursi';
