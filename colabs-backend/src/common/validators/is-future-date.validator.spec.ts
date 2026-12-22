import { validateSync } from 'class-validator';
import { IsFutureDate } from './is-future-date.validator';

class Dto {
  @IsFutureDate({ message: 'La fecha programada debe ser futura' })
  scheduledAt!: string;
}

describe('IsFutureDate', () => {
  it('accepts a future ISO date', () => {
    const dto = new Dto();
    dto.scheduledAt = new Date(Date.now() + 60_000).toISOString();
    expect(validateSync(dto)).toHaveLength(0);
  });

  it('rejects a past date', () => {
    const dto = new Dto();
    dto.scheduledAt = new Date(Date.now() - 60_000).toISOString();
    const errors = validateSync(dto);
    expect(errors).toHaveLength(1);
  });

  it('rejects an invalid date', () => {
    const dto = new Dto();
    dto.scheduledAt = 'not-a-date';
    const errors = validateSync(dto);
    expect(errors).toHaveLength(1);
  });
});
