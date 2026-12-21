import {
  Entity,
  Column,
  CreateDateColumn,
  ManyToOne,
  OneToMany,
  OneToOne,
  JoinColumn,
  Index,
} from 'typeorm';
import { User } from '../../users/entities/user.entity';
import { Occupation } from '../../occupation/entities/occupation.entity';
import { ProfileColab } from '../../profile-colab/entities/profile-colab.entity';
import { Proposal } from 'src/modules/proposal/entities/proposal.entity';
import { CommentRequest } from './comment-request.entity';
import { BaseEntity } from 'src/common/entities/base.entity';
import { CancelledBy } from 'src/common/enums/cancelled-by.enum';

@Entity('service_requests')
export class ServiceRequest extends BaseEntity {
  @Column({ name: 'user_id' })
  userId!: string;

  @Column({ name: 'occupation_id' })
  occupationId!: string;

  @Column({
    type: 'geography',
    spatialFeatureType: 'Point',
    srid: 4326,
    nullable: true,
  })
  location?: string;

  // Ubicación desplazada 150–400 m: es la única que ven los colaboradores antes de ser elegidos
  @Column({
    name: 'approx_location',
    type: 'geography',
    spatialFeatureType: 'Point',
    srid: 4326,
    nullable: true,
    select: false,
  })
  approxLocation?: string;

  @Column({ type: 'varchar', length: 255, nullable: true })
  direction?: string;

  @Column({ nullable: true, type: 'text' })
  description?: string;

  @Column({ name: 'profile_colab_id', nullable: true })
  profileColabId?: string;

  @Index('UQ_service_requests_reopened_from_id', { unique: true })
  @Column({ name: 'reopened_from_id', type: 'uuid', nullable: true })
  reopenedFromId?: string;

  @CreateDateColumn({ name: 'creation_date', type: 'timestamptz' })
  creationDate!: Date;

  @Column({ name: 'acceptance_date', type: 'timestamptz', nullable: true })
  acceptanceDate?: Date;

  @Column({ name: 'completion_date', type: 'timestamptz', nullable: true })
  completionDate?: Date;

  @Column({ name: 'scheduled_at', type: 'timestamptz', nullable: true })
  scheduledAt?: Date | null;

  @Column({ name: 'reminder_sent_at', type: 'timestamptz', nullable: true })
  reminderSentAt?: Date | null;

  @Column({ name: 'cancelled_by', type: 'varchar', nullable: true })
  cancelledBy?: CancelledBy | null;

  @Column({ name: 'cancelled_at', type: 'timestamptz', nullable: true })
  cancelledAt?: Date | null;

  @ManyToOne(() => User)
  @JoinColumn({ name: 'user_id' })
  user!: User;

  @ManyToOne(() => Occupation, (occupation) => occupation.serviceRequests)
  @JoinColumn({ name: 'occupation_id' })
  occupation!: Occupation;

  @ManyToOne(() => ProfileColab, { nullable: true })
  @JoinColumn({ name: 'profile_colab_id' })
  profileColab?: ProfileColab;

  @OneToMany(() => Proposal, (proposal) => proposal.serviceRequest)
  proposals!: Proposal[];

  @OneToOne(() => CommentRequest, (comment) => comment.serviceRequest)
  commentRequest?: CommentRequest;
}
