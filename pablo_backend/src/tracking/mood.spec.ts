import { computeMood } from './mood';

describe('computeMood', () => {
  it('az uyku her şeyden önce gelir', () => {
    expect(computeMood({ sleep: 5, steps: 12000, focus: 120 }, 10).code).toBe('tired');
  });

  it('çok ekran süresi gözleri yorar', () => {
    expect(computeMood({ sleep: 8, screenTime: 7 }, 10).code).toBe('strained');
  });

  it('iki iyi alışkanlık mutlu eder', () => {
    expect(computeMood({ steps: 7000, sleep: 7.5 }, 10).code).toBe('happy');
  });

  it('akşam hareketsizlik sıkılır, sabah değil', () => {
    expect(computeMood({}, 19).code).toBe('bored');
    expect(computeMood({}, 9).code).toBe('neutral');
  });

  it('hastalık her şeyden önce gelir', () => {
    expect(computeMood({ sleep: 5, steps: 12000 }, 10, { sick: true }).code).toBe('sick');
  });

  it('adım takibi kapalıysa hareketsizlikten yakınmaz', () => {
    expect(computeMood({}, 19, { tracksSteps: false }).code).toBe('neutral');
  });

  it('girilmemiş ekran süresi iyi sayılmaz', () => {
    expect(computeMood({ steps: 7000 }, 10).code).toBe('neutral');
  });
});
