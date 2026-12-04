(() => {
 const hero = document.querySelector('.hero-lead');
 const background = hero.querySelector('.hero-bg');
 const canvas = document.createElement('canvas');
 const gl = canvas.getContext('webgl', { alpha: true, antialias: false, premultipliedAlpha: false, depth: false, stencil: false });
 if (!gl) return;
 const vertex = 'attribute vec2 point;void main(){gl_Position=vec4(point,0.,1.);}';
 const fragment = `precision highp float;
 uniform vec2 resolution;
 uniform float time;
 uniform vec3 density;
 float hash(vec3 p){p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
 float noise(vec3 p){
  vec3 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);
  return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
 }
 float ink(vec2 p,float phase){
  vec3 q=vec3(p,time*.045+phase);
  q.xy+=vec2(noise(vec3(p*.55,time*.035+phase)),noise(vec3(p*.55+17.,time*.03+phase)))-.5;
  q.x-=time*.022;
  float sum=0.,weight=.533333;
  for(int i=0;i<4;i++){sum+=noise(q)*weight;q=q*2.+vec3(7.1,3.7,9.2);weight*=.5;}
  return clamp(7.*(.5+(sum-.5)*.85)+density.z,0.,1.);
 }
 void main(){
  vec2 uv=gl_FragCoord.xy/resolution;
  vec2 p=vec2(uv.x,1.-uv.y)*vec2(1440.,900.);
  float a=ink(p*vec2(.005,.008),8.)*density.x;
  float b=ink(p*vec2(.007,.004)+vec2(19.,11.),29.)*density.y;
  gl_FragColor=vec4(.473,.642,.517,1.-(1.-a)*(1.-b));
 }`;
 const compile = (type, source) => {
   const shader = gl.createShader(type);
   gl.shaderSource(shader, source); gl.compileShader(shader);
   return gl.getShaderParameter(shader, gl.COMPILE_STATUS) ? shader : null;
 };
 const vs = compile(gl.VERTEX_SHADER, vertex), fs = compile(gl.FRAGMENT_SHADER, fragment);
 if (!vs || !fs) return;
 const program = gl.createProgram();gl.attachShader(program, vs);gl.attachShader(program, fs);gl.linkProgram(program);
 if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return;
 gl.useProgram(program);
 const buffer = gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
 gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1,1,-1,-1,1,-1,1,1,-1,1,1]), gl.STATIC_DRAW);
 const point = gl.getAttribLocation(program,'point');gl.enableVertexAttribArray(point);gl.vertexAttribPointer(point,2,gl.FLOAT,false,0,0);
 const clock = gl.getUniformLocation(program,'time'), size = gl.getUniformLocation(program,'resolution');
 gl.uniform3f(gl.getUniformLocation(program,'density'),.48,.26,-3.1);
 background.prepend(canvas);background.classList.add('ink-ready');
 const reduced = matchMedia('(prefers-reduced-motion: reduce)');
 let lost = false, visible = false, frame = 0, elapsed = 0, last = 0, drawn = 0;
 const draw = () => {gl.uniform1f(clock,elapsed*2/1000);gl.drawArrays(gl.TRIANGLES,0,6);};
 const resize = () => {
   if (lost) return;
   const rect = background.getBoundingClientRect();
   canvas.width = Math.max(1,Math.ceil(rect.width/4));canvas.height = Math.max(1,Math.ceil(rect.height/4));
   gl.viewport(0,0,canvas.width,canvas.height);gl.uniform2f(size,canvas.width,canvas.height);draw();
 };
 const tick = now => {
   if (last) elapsed += now-last;
   last = now;
   if (now-drawn >= 1000/30-1) {draw();drawn=now;}
   frame = requestAnimationFrame(tick);
 };
 const update = () => {
   const moving = !lost && visible && !document.hidden && !reduced.matches;
   hero.dataset.moving = String(moving);
   if (!moving) {cancelAnimationFrame(frame);frame=0;last=0;}
   else if (!frame) frame=requestAnimationFrame(tick);
 };
 new ResizeObserver(resize).observe(background);
 new IntersectionObserver(([entry]) => {visible=entry.isIntersecting;update();}).observe(hero);
 document.addEventListener('visibilitychange',update);
 reduced.addEventListener('change',update);
 canvas.addEventListener('webglcontextlost', event => {event.preventDefault();lost=true;update();background.classList.remove('ink-ready');});
 resize();update();
})();
