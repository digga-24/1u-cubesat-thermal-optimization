clear;
clc;
close all;

repoRoot = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(repoRoot));

setup_parameters;

% SIMULATION - Find optimal f, R_cond
simSize = 15; %generates simSize^2 simulations
f_vec = linspace(0.2, 1, simSize); 
R_vec = linspace(1, 10, simSize);

T_max = zeros(simSize);
T_min = zeros(simSize);
SoC_min = zeros(simSize);
P_avg = zeros(simSize);

for ii = 1:length(f_vec)

    f = f_vec(ii);
        alpha_eff = alpha_black*f + alpha_polished*(1-f);
        epsilon_eff = epsilon_black*f + epsilon_polished*(1-f);
        k_rad = epsilon_eff*sigma;
        Q_solar = alpha_eff*1361*A_face;

    for j = 1:length(R_vec)

        k_cond = L_cond/(A_cond * R_vec(j));
        out = sim('cubeSatReviewed.slx');       
        validTime = out.T_b.Time > 16200;

        T_max (ii, j) = max(out.T_b.Data(validTime));
        T_min (ii, j) = min(out.T_b.Data(validTime));
        SoC_min (ii, j) = min(out.SoC.Data(validTime));
        P_avg(ii, j) = mean(out.P_heater.Data(out.P_heater.Time > t_safe));
    end

end

% Find optimal values and their index
valid = (T_max <= 308) & (T_min >= 273) & (SoC_min >= 0.7);

P_valid = P_avg;
P_valid(~valid) = NaN;

[P_opt, idx] = min(P_valid(:));

[m, n] = ind2sub(size(P_valid), idx);
f_opt = f_vec(m);
R_opt = R_vec(n);


% Graph a heatmap of the simulations
figure('Color', 'w');
heatmap(round(R_vec, 2), round(f_vec, 2), P_valid);
xlabel('R_{cond} [K/W]');
ylabel('f [-]');
title('Average heater power during Safe Mode [W]')
exportgraphics(gcf, fullfile(repoRoot, 'figures', 'tradeoff_heatmap.png'), 'Resolution', 300);


% Relaunch simulink after updating parameters w/ optimal values
f = f_opt;
alpha_eff = alpha_black*f + alpha_polished*(1-f);
epsilon_eff = epsilon_black*f + epsilon_polished*(1-f);
k_rad = epsilon_eff * sigma;
Q_solar = alpha_eff * 1361 * A_face;
k_cond = L_cond / (A_cond * R_opt);

out_opt = sim('cubeSatReviewed');


% Graph the optimal simulation
figure('Color', 'w', 'Position', [100 100 800 650]);

subplot(3, 1, 1);
plot(out_opt.T_b.Time / 3600, out_opt.T_b.Data, 'LineWidth', 1.2);
yline([273 308], '--r', 'LineWidth', 1);
ylabel('T_b [K]'); grid on;
title(sprintf('Optimal Configuration (f = %.2f, R_{cond} = %.2f K/W)', f_opt, R_opt));

subplot(3, 1, 2);
plot(out_opt.SoC.Time / 3600, out_opt.SoC.Data * 100, 'LineWidth', 1.2);
yline(70, '--r', 'LineWidth', 1);
ylabel('SoC [%]'); grid on;

subplot(3, 1, 3);
stairs(out_opt.P_heater.Time / 3600, out_opt.P_heater.Data, 'LineWidth', 1.2);
ylabel('P_{heater} [W]'); xlabel('Time [h]'); grid on;

% Save the graphs in hi-res
exportgraphics(gcf, fullfile(repoRoot, 'figures', 'optimal_timeseries.png'), 'Resolution', 300);
fprintf('Opt: f = %.2f, R_cond = %.2f K/W, P_avg = %.3f W\n', f_opt, R_opt, P_opt)