function par = nominalPar(F)
par.c0 = F.p(1); par.k = F.p(2); par.a1 = F.p(3); par.a2 = F.p(4);
par.a3 = F.p(5); par.cl = F.p(6); par.fpl = F.fpl; par.pitLoss = F.pit.mean;
end
