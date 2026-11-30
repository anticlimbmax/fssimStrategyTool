function g = tyreEffect(p, age)
% Lap-time loss (s) from tyre age. p = [c0 k a1 a2 a3 cliff]
g = p(3)*age + p(4)*age.^2 + p(5)*max(age - p(6), 0);
end
