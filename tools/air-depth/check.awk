# F20: an independent check of air-depth.cpp. It shares no code with it or the game: its own integration of the
# atmosphere (1 m midpoint steps from 1 bar down), its own lift, thrust, and balloon and wing weight balances at the
# sizes air-depth.cpp found (typed in below). Carried weight and mass should agree. Run: awk -f tools/air-depth/check.awk
function psat(T){return 611.657*exp(-5420*(1/T-1/273.16))}
function nh(T){return 6060*exp(-3753*(1/T-1/195.4))}
function M(P,T, w,a,d){w=psat(T)/P;if(w>.005)w=.005;a=nh(T)/P;if(a>4e-4)a=4e-4;d=1-w-a;return (d*(.11*4.002602+.0045*16.0425+.8855*2.01588)+w*18.01528+a*17.0305)/1000}
BEGIN{R=8.314462618;g=10.4;lr=g/12000;P=1e5;z=0;dz=1;split("1 2 4 7",t," ");k=1;
 while(k<=4){T=165+lr*z; if(P>=t[k]*1e5*0.9999999){m=M(P,T);rho=P*m/(R*T);lift=rho-P*2.01588e-3/(R*(T+191.99));
   A=3.14159265*4; st=(2*rho*A*(170000)^2)^(1/3);
   printf "%d bar z=-%d T=%.1f rho=%.4f lift=%.4f static=%.0f H2Oppm=%.2f V(9998)=%.0f\n",t[k],z,T,rho,lift,st,1e6*(psat(T)/P<.005?psat(T)/P:.005),9998/lift; 
   # balloon closure: volume from report
   split("11312 6006 3486 2217",V," ");v=V[k];a=4*3.14159265*(3*v/(4*3.14159265))^(2/3);q=a*192;o2=.5*q/241.8e3*.0319988*60;eo=2*1e4/.3/802300*.0319988*60;u=1-t[k]/50;mn=60*u/(o2+eo);ch=eo*16.0425/(2*31.9988)*mn/u;tk=152*R*T/5e6*(60/.0319988+ch/.0160425);mass=100+40+80+15+10+12.5+60+ch+tk+.3*a;
   l2=rho-P*2.01588e-3/(R*(T+192)); printf "   balloon: lift %.0f kg, mass %.0f kg, O2 %.2f kg/min, %.0f min\n",l2*v,mass,o2,mn;
   split("0 83.4 34.6 19.7",S," ");s=S[k]; if(s>0){carry=.5*rho*400*1.5*s/g; CL=1.5/1.69;CD=.05+CL*CL/(3.14159265*.8*8);D=carry*g*CD/CL;Vc=26;disc=3.14159265;w=-Vc/2+sqrt(Vc*Vc/4+D/(2*rho*disc));sh=D*(Vc+w)/.85;o=2*sh/.3/802300*.0319988*60;mn=10*u/o;c=o*16.0425/(2*31.9988)*mn/u;mass=220+10+1.25*1.5*sh/1000+10+10*152*R*T/5e6/.0319988+c+c*152*R*T/5e6/.0160425+4*s;printf "   wing 20 m/s: carries %.0f kg, mass %.0f kg, L/D %.1f, %.1f kW, %.0f min\n",carry,mass,CL/CD,sh/1000,mn}
   k++}
  s1=M(P,T)*g/(R*T)*P; Pm=P+s1*dz/2;Tm=T+lr*dz/2; P+=M(Pm,Tm)*g/(R*Tm)*Pm*dz; z+=dz}}
