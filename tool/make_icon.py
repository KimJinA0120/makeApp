import pymupdf, sys, os
out = sys.argv[1]
# 108x108 판 (안드로이드 적응형 아이콘 기준). 안전 영역은 가운데 66
FG = '''
<g>
  <!-- 문서 -->
  <path d="M33 26 h30 l12 12 v44 a3 3 0 0 1 -3 3 h-39 a3 3 0 0 1 -3 -3 v-53 a3 3 0 0 1 3 -3z" fill="#ffffff"/>
  <path d="M63 26 v9 a3 3 0 0 0 3 3 h9z" fill="#c5cae9"/>
  <!-- 사진 칸 -->
  <rect x="36" y="42" width="36" height="22" rx="2" fill="#bbdefb"/>
  <circle cx="64" cy="48" r="3" fill="#ffca28"/>
  <clipPath id="pc"><rect x="36" y="42" width="36" height="22" rx="2"/></clipPath>
  <path d="M36 64 l11 -12 l8 8 l5 -5 l12 9 z" fill="#42a5f5" clip-path="url(#pc)"/>
  <!-- 글줄 -->
  <rect x="36" y="69" width="26" height="3" rx="1.5" fill="#9fa8da"/>
  <rect x="36" y="75" width="18" height="3" rx="1.5" fill="#9fa8da"/>
  <!-- 확인 표시 -->
  <circle cx="74" cy="76" r="11" fill="#43a047" stroke="#3949ab" stroke-width="2.5"/>
  <path d="M68.5 76 l4 4 l7.5 -8" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
</g>'''
BG = '#3949ab'
def svg(body, size): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 108 108">{body}</svg>'
def render(body, px, path):
    doc = pymupdf.open(stream=svg(body, 108).encode(), filetype='svg')
    pix = doc[0].get_pixmap(matrix=pymupdf.Matrix(px/108, px/108), alpha=True)
    pix.save(path)
# 옛 방식 아이콘: 둥근 네모 배경 + 그림 (조금 키움)
legacy = f'<rect x="4" y="4" width="100" height="100" rx="22" fill="{BG}"/><g transform="translate(54 54) scale(1.25) translate(-54 -55)">{FG}</g>'
ADAPT = f'<g transform="translate(54 54) scale(0.85) translate(-54 -55)">{FG}</g>'
dens = {'mdpi':1,'hdpi':1.5,'xhdpi':2,'xxhdpi':3,'xxxhdpi':4}
for d,k in dens.items():
    p=f'{out}/mipmap-{d}'; os.makedirs(p,exist_ok=True)
    render(legacy, int(48*k), f'{p}/ic_launcher.png')
    render(ADAPT, int(108*k), f'{p}/ic_launcher_foreground.png')
render(legacy, 512, f'{out}/preview.png')
render(f'<rect width="108" height="108" fill="{BG}"/>'+ADAPT, 432, f'{out}/preview_round.png')
