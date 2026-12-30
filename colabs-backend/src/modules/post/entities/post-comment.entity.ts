import {
  Entity,
  Column,
  CreateDateColumn,
  ManyToOne,
  OneToMany,
  JoinColumn,
  Index,
} from 'typeorm';
import { User } from '../../users/entities/user.entity';
import { Post } from './post.entity';
import { BaseEntity } from 'src/common/entities/base.entity';

@Entity('post_comments')
@Index('idx_post_comments_parent_comment_id', ['parentCommentId'])
export class PostComment extends BaseEntity {
  @Column({ name: 'user_id' })
  userId!: string;

  @Column({ name: 'post_id' })
  postId!: string;

  @Column({ name: 'parent_comment_id', type: 'uuid', nullable: true })
  parentCommentId?: string | null;

  @Column({ nullable: true })
  comment?: string;

  @CreateDateColumn({ name: 'creation_date', type: 'timestamptz' })
  creationDate!: Date;

  @ManyToOne(() => User)
  @JoinColumn({ name: 'user_id' })
  user!: User;

  @ManyToOne(() => Post, (post) => post.comments)
  @JoinColumn({ name: 'post_id' })
  post!: Post;

  @ManyToOne(() => PostComment, (comment) => comment.replies, {
    nullable: true,
    onDelete: 'SET NULL',
  })
  @JoinColumn({ name: 'parent_comment_id' })
  parent?: PostComment | null;

  @OneToMany(() => PostComment, (comment) => comment.parent)
  replies?: PostComment[];
}
