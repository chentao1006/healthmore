#include <cmath>
#include <vector>
#include <algorithm>
#include <array>
#include <iostream>
#include <fstream>
#include <thread>
#include <atomic>
#include <limits>
#include <string>
using namespace std;
struct V{double x,y,z; V operator+(V b)const{return{x+b.x,y+b.y,z+b.z};} V operator-(V b)const{return{x-b.x,y-b.y,z-b.z};} V operator*(double s)const{return{x*s,y*s,z*s};} V operator/(double s)const{return *this*(1/s);} V operator*(V b)const{return{x*b.x,y*b.y,z*b.z};}};
double dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
V cross(V a,V b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
V norm(V a){return a/sqrt(dot(a,a));}
V mn(V a,V b){return{min(a.x,b.x),min(a.y,b.y),min(a.z,b.z)};}
V mx(V a,V b){return{max(a.x,b.x),max(a.y,b.y),max(a.z,b.z)};}
double at(V a,int i){return i==0?a.x:i==1?a.y:a.z;}
struct Tri{V a,b,c,na,nb,nc;int mat;};
vector<Tri> tr;
struct Node{V lo,hi;int l=-1,r=-1,s=0,n=0;};
vector<Node> nodes;
vector<int> inds;
V centroid(int i){return (tr[i].a+tr[i].b+tr[i].c)/3;}
int build(int s,int e){Node n; n.lo={1e9,1e9,1e9};n.hi={-1e9,-1e9,-1e9};for(int i=s;i<e;i++){auto t=tr[inds[i]];n.lo=mn(n.lo,mn(t.a,mn(t.b,t.c)));n.hi=mx(n.hi,mx(t.a,mx(t.b,t.c)));}int j=nodes.size();nodes.push_back(n);if(e-s<=5){nodes[j].s=s;nodes[j].n=e-s;return j;}V d=n.hi-n.lo;int a=d.x>d.y?(d.x>d.z?0:2):(d.y>d.z?1:2);int m=(s+e)/2;nth_element(inds.begin()+s,inds.begin()+m,inds.begin()+e,[&](int i,int j){return at(centroid(i),a)<at(centroid(j),a);});int l=build(s,m),r=build(m,e);nodes[j].l=l;nodes[j].r=r;return j;}
struct Hit{double t=1e9,u=0,v=0;int i=-1;};
bool bbox(Node &n,V o,V d,double maxT){double a=0,b=maxT;for(int i=0;i<3;i++){double q=at(d,i);if(abs(q)<1e-12){if(at(o,i)<at(n.lo,i)||at(o,i)>at(n.hi,i))return false;continue;}double t0=(at(n.lo,i)-at(o,i))/q,t1=(at(n.hi,i)-at(o,i))/q;if(t0>t1)swap(t0,t1);a=max(a,t0);b=min(b,t1);if(a>b)return false;}return true;}
void intersect(int nd,V o,V d,Hit &h){auto &n=nodes[nd];if(!bbox(n,o,d,h.t))return;if(n.n){for(int j=n.s;j<n.s+n.n;j++){int i=inds[j];auto &t=tr[i];V e=t.b-t.a,f=t.c-t.a,p=cross(d,f);double det=dot(e,p);if(abs(det)<1e-10)continue;double inv=1/det;V q=o-t.a;double u=dot(q,p)*inv;if(u<0||u>1)continue;V g=cross(q,e);double v=dot(d,g)*inv;if(v<0||u+v>1)continue;double l=dot(f,g)*inv;if(l>1e-5&&l<h.t)h={l,u,v,i};}}else{intersect(n.l,o,d,h);intersect(n.r,o,d,h);}}
struct Pair{V light,dark; Pair operator+(Pair b)const{return{light+b.light,dark+b.dark};} Pair operator*(double f)const{return{light*f,dark*f};} Pair operator/(double f)const{return{light/f,dark/f};}};
V srgbToLinear(V s){auto f=[](double v){return v <= .04045 ? v/12.92 : pow((v+.055)/1.055,2.4);};return {f(s.x),f(s.y),f(s.z)};}
Pair env(V d,bool primary,bool reflected){
 static V bg=srgbToLinear({8./255,9./255,11./255});
 if(primary)return{{1,1,1},bg};
 if(!reflected)return{{.81,.81,.81},bg};
 // Soft photographic studio panels: dark surround, broad overhead diffuser and short bright strip.
 double l=.27+.42*max(0.,d.z);
 double panel=exp(-pow((d.x+.22)/.48,4)-pow((d.y-.10)/.65,4));
 double strip=exp(-pow((d.x+.59)/.17,2)-pow((d.y-.36)/.55,4));
 l+=1.9*panel+12.0*strip;
 return {{l,l,l},{l,l,l}};
}
V absorption[3]={{2.8,7.84,.10},{8.85,3.14,.08},{.05,2.46,8.96}}; V frostTint[3]={{.43,.025,.99},{.005,.21,1.},{1.,.29,.006}};
thread_local unsigned int rng=123456789; double rand01(){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return (rng+0.5)/4294967296.0;}
Pair trace(V o,V d,int medium,int depth,double weight,bool reflected=false){Hit h;intersect(0,o,d,h);if(h.i<0||depth>9||weight<.004)return env(d,depth==0,reflected);auto &t=tr[h.i];V pos=o+d*h.t;V ng=norm(cross(t.b-t.a,t.c-t.a));V n=norm(t.na*(1-h.u-h.v)+t.nb*h.u+t.nc*h.v);if(dot(n,ng)<0)n=n*(-1);bool enter=dot(d,ng)<0; if(!enter)n=n*(-1);
V tangent=norm(cross(n,abs(n.z)<.9?V{0,0,1}:V{0,1,0})); V bitangent=cross(n,tangent);
double phi=2*M_PI*rand01(),rr=.009*sqrt(-2*log(max(.0001,rand01())));
V m=norm(n+tangent*(rr*cos(phi))+bitangent*(rr*sin(phi)));
if(dot(d,m)<-.04)n=m;
double ci=max(0.,-dot(d,n));double n1=enter?1.:1.52,n2=enter?1.52:1.;double eta=n1/n2;double k=1-eta*eta*(1-ci*ci);double r0=pow((n1-n2)/(n1+n2),2),F=r0+(1-r0)*pow(1-ci,5.);V refl=norm(d+n*(2*ci));Pair out;
if(k<0){out=trace(pos+ng*(enter?1e-4:-1e-4),refl,medium,depth+1,weight,true);}
else {V refr=norm(d*eta+n*(eta*ci-sqrt(k)));Pair a=trace(pos+ng*(enter?1e-4:-1e-4),refl,medium,depth+1,weight*F,true);Pair b=trace(pos+ng*(enter?-1e-4:1e-4),refr,enter?t.mat:-1,depth+1,weight*(1-F),reflected);out=a*F+b*(1-F);}
if(enter){double tintMix=t.mat==2?.49:.38;auto shade=[&](V col,double fill){double lum=dot(col,V{.2126,.7152,.0722});return col*(1-tintMix)+frostTint[t.mat]*(tintMix*(.8+.2*sqrt(max(0.,min(1.,lum))))*fill);};out={shade(out.light,1.05),shade(out.dark,.87)};}
if(medium>=0){auto q=absorption[medium];V T={exp(-q.x*h.t),exp(-q.y*h.t),exp(-q.z*h.t)};V scatter=frostTint[medium]*V{1-T.x,1-T.y,1-T.z}*.09;out={out.light*T+scatter,out.dark*T+scatter};}return out;}
vector<V> path;
void add(V a,V b,V c,V d){for(int i=0;i<48;i++){double t=i/48.,s=1-t;V q=a*(s*s*s)+b*(3*s*s*t)+c*(3*s*t*t)+d*(t*t*t);path.push_back({q.x/214,-q.y/214*1.18,0});}}
void makepath(){
 auto P=[](double x,double y){return V{x,y,0};};
 // Analytic left half, exactly mirrored; aligned adjacent control vectors preserve tangency.
 V p0=P(0,194),p1=P(-76,149),p2=P(-214,-47),p3=P(-107,-181),p4=P(0,-121);
 add(p0,P(-16,194),P(-50,170),p1);
 add(p1,P(-102,128),P(-214,28),p2);
 add(p2,P(-214,-122),P(-164,-181),p3);
 add(p3,P(-50,-181),P(-24,-151),p4);
 // Mirror the exact same cubic control points in reverse order, not independent geometry.
 add(p4,P(24,-151),P(50,-181),P(107,-181));
 add(P(107,-181),P(164,-181),P(214,-122),P(214,-47));
 add(P(214,-47),P(214,28),P(102,128),P(76,149));
 add(P(76,149),P(50,170),P(16,194),p0);
 double area=0;for(int i=0;i<path.size();i++)area+=cross(path[i],path[(i+1)%path.size()]).z;if(area<0)reverse(path.begin(),path.end());
}
void push(V a,V b,V c,V na,V nb,V nc,int m){if(dot(cross(b-a,c-a),na+nb+nc)<0){swap(b,c);swap(nb,nc);}tr.push_back({a,b,c,na,nb,nc,m});}
bool inside(V p,V a,V b,V c){double e=cross(b-a,p-a).z,f=cross(c-b,p-b).z,g=cross(a-c,p-c).z;return e>=-1e-8&&f>=-1e-8&&g>=-1e-8;}
void face(vector<V> v,double z,int m,bool top){vector<int> k;for(int i=0;i<v.size();i++)k.push_back(i);int guard=0;V n={0,0,top?1.:-1.};while(k.size()>2&&guard++<10000){bool found=false;for(int j=0;j<k.size();j++){int a=k[(j+k.size()-1)%k.size()],b=k[j],c=k[(j+1)%k.size()];if(cross(v[b]-v[a],v[c]-v[b]).z<=1e-10)continue;bool good=true;for(int x:k)if(x!=a&&x!=b&&x!=c&&inside(v[x],v[a],v[b],v[c])){good=false;break;}if(good){push(v[a],v[b],v[c],n,n,n,m);k.erase(k.begin()+j);found=true;break;}}if(!found)break;}}
void mesh(double z,int m){int N=path.size(),K=12;double radius=.025,half=.034;vector<V> outward(N);for(int i=0;i<N;i++){V tangent=norm(path[(i+1)%N]-path[(i+N-1)%N]);outward[i]={tangent.y,-tangent.x,0};}vector<vector<V>> a(K+1,vector<V>(N)),nn=a;
for(int j=0;j<=K;j++){double th=-M_PI/2+M_PI*j/K;double r=radius*(1-cos(th));double Z=z+(half-radius)*(j<K/2?-1:1)+radius*sin(th);if(j==K/2) Z=z+(half-radius);for(int i=0;i<N;i++){a[j][i]=path[i]*(1-r)+V{0,0,Z};nn[j][i]=outward[i]*cos(th)+V{0,0,sin(th)};}}
for(int j=0;j<K;j++)for(int i=0;i<N;i++){int b=(i+1)%N;push(a[j][i],a[j][b],a[j+1][b],nn[j][i],nn[j][b],nn[j+1][b],m);push(a[j][i],a[j+1][b],a[j+1][i],nn[j][i],nn[j+1][b],nn[j+1][i],m);}
face(a[0],z-half,m,false);face(a[K],z+half,m,true);
}
void obj(){ofstream f("HealthSet-stable-heart.obj");f<<"# Three beveled solid heart plates. Z is stack axis.\nmtllib HealthSet-stable-heart.mtl\n";int i=1,last=-1;for(auto&t:tr){if(last!=t.mat){last=t.mat;f<<"o Heart_"<<last+1<<"\nusemtl Glass_"<<last+1<<"\n";}for(auto p:{t.a,t.b,t.c})f<<"v "<<p.x<<" "<<p.y<<" "<<p.z<<"\n";for(auto n:{t.na,t.nb,t.nc})f<<"vn "<<n.x<<" "<<n.y<<" "<<n.z<<"\n";f<<"f "<<i<<"//"<<i<<" "<<i+1<<"//"<<i+1<<" "<<i+2<<"//"<<i+2<<"\n";i+=3;}
ofstream g("HealthSet-stable-heart.mtl");for(int i=0;i<3;i++)g<<"newmtl Glass_"<<i+1<<"\nKd "<<frostTint[i].x<<" "<<frostTint[i].y<<" "<<frostTint[i].z<<"\nKs 1 1 1\nNs 300\nNi 1.52\nd 0.45\nillum 7\n\n";}
int main(int argc,char**argv){int SIZE=argc>1?atoi(argv[1]):1024;int samples=argc>2?atoi(argv[2]):4;makepath();mesh(-.44,0);mesh(0,1);mesh(.44,2);obj();inds.resize(tr.size());for(int i=0;i<inds.size();i++)inds[i]=i;build(0,inds.size());cerr<<"triangles "<<tr.size()<<" nodes "<<nodes.size()<<"\n";vector<unsigned char> image(SIZE*SIZE*3),night(SIZE*SIZE*3);atomic<int> row{0};V dir=norm(V{0,.86,-.5102940}),up={0,.5102940,.86};int threads=std::min(9u,thread::hardware_concurrency());vector<thread> workers;for(int t=0;t<threads;t++)workers.emplace_back([&](){while(true){int y=row++;if(y>=SIZE)break;for(int x=0;x<SIZE;x++){Pair col{{0,0,0},{0,0,0}};for(int s=0;s<samples;s++){rng=(unsigned int)((y*SIZE+x)*1664525u+s*1013904223u+12345u);double jx=rand01(),jy=rand01();double X=((x+jx)*1024/SIZE-625)/233,Y=-((y+jy)*1024/SIZE-375)/233;V o=V{X,0,0}+up*Y-dir*6;col=col+trace(o,dir,-1,0,1);}col=col/samples;int i=(y*SIZE+x)*3;for(int k=0;k<3;k++){auto encode=[&](V c){double v=max(0.,min(1.,at(c,k)));double rgb=v<=.0031308?12.92*v:1.055*pow(v,1/2.4)-.055;return (unsigned char)(rgb*255+.5);};image[i+k]=encode(col.light);night[i+k]=encode(col.dark);}}}});for(auto&t:workers)t.join();auto save=[&](const char* name,vector<unsigned char>&pixels){ofstream f(name,ios::binary);f<<"P6\n"<<SIZE<<" "<<SIZE<<"\n255\n";f.write((char*)pixels.data(),pixels.size());};save("light.ppm",image);save("dark.ppm",night);}
