import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.ticker import FuncFormatter
BLUE, ORANGE, TXT, TXT2, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e6e6e6'
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 9})
fig, ax = plt.subplots(figsize=(6.4, 3.4), dpi=200)
rows = [1242, 3726, 7452, 13664, 50931]
# clustered index scan: measured at k = 2, 5, 10, 40 (constant)
ax.plot(rows[1:], [6085]*4, color=BLUE, lw=2, marker='o', ms=6, mec='white', mew=1.5, zorder=3)
# index seek + key lookup: measured at k = 0 (optimizer) and k = 40 (forced)
ax.plot([1242, 50931], [3817, 156076], color=ORANGE, lw=2, marker='o', ms=6, mec='white', mew=1.5, zorder=3)
be = 6085/3.07
ax.plot([be, be], [6085, 400000], color=TXT2, lw=1, ls=(0,(3,3)), zorder=1)
ax.text(be*1.06, 60000, 'break-even\n≈ 2,000 rows', color=TXT2, fontsize=8, va='center')
ax.text(52000, 6085, '  clustered index scan\n  (6,085 reads)', color=TXT, fontsize=8, va='center')
ax.text(52000, 156076, '  index seek + key lookup\n  (forced, 156,076 reads)', color=TXT, fontsize=8, va='center')
ax.text(1242, 3817*0.62, 'index plan chosen\n1,242 rows: 3,817 reads', color=TXT, fontsize=8, ha='left', va='top')
ax.set_xscale('log'); ax.set_yscale('log')
ax.set_xlim(800, 300000); ax.set_ylim(1500, 400000)
fmt = FuncFormatter(lambda v, p: f'{int(v):,}')
ax.xaxis.set_major_formatter(fmt); ax.yaxis.set_major_formatter(fmt)
ax.set_xticks([1000, 10000, 100000]); ax.set_yticks([2000, 10000, 100000])
ax.minorticks_off()
ax.set_xlabel('Matching rows (log scale)', color=TXT2); ax.set_ylabel('Logical reads (log scale)', color=TXT2)
ax.grid(True, color=GRID, lw=0.8); ax.set_axisbelow(True)
for s in ['top', 'right']: ax.spines[s].set_visible(False)
for s in ['left', 'bottom']: ax.spines[s].set_color('#bbbbbb')
ax.tick_params(colors=TXT2)
ax.set_title('Logical reads of student_big by number of matching rows', loc='left', fontsize=10, color=TXT)
fig.tight_layout(); fig.savefig('lab5_selectivity.png')
