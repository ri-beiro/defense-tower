import { useEffect, type ButtonHTMLAttributes, type CSSProperties, type ReactNode } from 'react';
import { iconUrl, type IconName } from '../../game/rendering/art/icons';
import { audio } from '../../game/audio/audio';

export function Icon({ name, size = 24, className, style }: { name: IconName; size?: number; className?: string; style?: CSSProperties }) {
  return <img className={'icon ' + (className ?? '')} src={iconUrl(name)} width={size} height={size} alt="" draggable={false} style={style} />;
}

type BtnProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: 'gold' | 'dark' | 'ghost' | 'danger' | 'arcane';
  icon?: IconName;
  size?: 'sm' | 'md' | 'lg';
  silent?: boolean;
};

export function Button({ variant = 'dark', icon, size = 'md', children, className, onClick, silent, ...rest }: BtnProps) {
  return (
    <button
      {...rest}
      className={`btn btn-${variant} btn-${size} ${className ?? ''}`}
      onClick={(e) => {
        if (!silent) audio.play(rest.disabled ? 'error' : 'click');
        onClick?.(e);
      }}
    >
      {icon && <Icon name={icon} size={size === 'lg' ? 28 : size === 'sm' ? 18 : 22} />}
      {children && <span className="btn-label">{children}</span>}
    </button>
  );
}

export function Panel({ children, className, title, onClose }: { children: ReactNode; className?: string; title?: ReactNode; onClose?: () => void }) {
  return (
    <div className={'panel ' + (className ?? '')}>
      {(title || onClose) && (
        <div className="panel-head">
          {title && <h2 className="panel-title">{title}</h2>}
          {onClose && (
            <button className="icon-btn" aria-label="Fechar" onClick={() => { audio.play('click'); onClose(); }}>
              <Icon name="close" size={22} />
            </button>
          )}
        </div>
      )}
      {children}
    </div>
  );
}

export function Modal({ children, onClose, className }: { children: ReactNode; onClose?: () => void; className?: string }) {
  useEffect(() => {
    if (!onClose) return;
    const h = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.stopPropagation();
        onClose();
      }
    };
    window.addEventListener('keydown', h, true);
    return () => window.removeEventListener('keydown', h, true);
  }, [onClose]);
  return (
    <div className={'modal-backdrop ' + (className ?? '')} onPointerDown={(e) => e.target === e.currentTarget && onClose?.()}>
      {children}
    </div>
  );
}

export function Stars({ count, max = 3, size = 28, animate = false }: { count: number; max?: number; size?: number; animate?: boolean }) {
  return (
    <div className={'stars' + (animate ? ' stars-anim' : '')}>
      {Array.from({ length: max }, (_, i) => (
        <Icon key={i} name={i < count ? 'star' : 'starEmpty'} size={size} style={animate ? { animationDelay: `${0.35 + i * 0.35}s` } : undefined} />
      ))}
    </div>
  );
}

export function Meter({ value, max, color, className }: { value: number; max: number; color?: string; className?: string }) {
  const pct = max > 0 ? Math.max(0, Math.min(1, value / max)) * 100 : 0;
  return (
    <div className={'meter ' + (className ?? '')}>
      <div className="meter-fill" style={{ width: pct + '%', background: color }} />
    </div>
  );
}

export function fmt(n: number) {
  return Math.round(n).toLocaleString('pt-BR');
}

export function fmtTime(sec: number) {
  const m = Math.floor(sec / 60);
  const s = Math.floor(sec % 60);
  return `${m}:${s.toString().padStart(2, '0')}`;
}
