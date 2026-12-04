# 1U CubeSat Thermal and SoC Simulation

A small MATLAB/Simulink project for a simplified 1U CubeSat in Low Earth Orbit (LEO). The model simulates the satellite's thermal behaviour and battery State of Charge (SoC), then runs a parameter sweep to find optimal coating and thermal-resistance values to minimize heater power during Safe Mode while keeping the battery between operational temperatures.

The project is built around a two-node thermal model (battery and chassis) coupled to a simple electrical energy model.

## Model overview

### Thermal model

The battery and the chassis are represented as two lumped thermal masses. They exchange heat through a conductive link with thermal resistance `R_cond`.

The battery receives the internal heat load and the heater input. The chassis receives solar heating and Earth infrared radiation, and exchanges radiation with deep space. The Earth IR contribution is included in the Simscape model; Earth albedo (reflected sunlight) is not modelled.

The main heat balances are:

$$
 m_b c_b \frac{\text dT_b}{\text dt} = Q_{\text{int}}(t) + Q_{\text{heater}}(t) - \frac{T_b-T_c}{R_{\text{cond}}}
$$

$$
 m_c c_c \frac{\text dT_c}{\text dt} = Q_{\text{solar}}(t) + Q_{\text{IR,Earth}}(t) + \frac{T_b-T_c}{R_{\text{cond}}} - Q_{\text{rad,space}}(t)
$$

Here, `T_b` and `T_c` are the battery and chassis temperatures. The Earth and deep-space radiation paths use separate exposed areas, based on the fraction `F` of the CubeSat surface facing Earth, estimated to be 30% for this model.

The effective solar absorptivity and infrared emissivity are calculated as a weighted average between black anodized and polished aluminium:

$$
\alpha_{\text{eff}} = f\alpha_{\text{black}} + (1-f)\alpha_{\text{polished}}
$$

$$
\varepsilon_{\text{eff}} = f\varepsilon_{\text{black}} + (1-f)\varepsilon_{\text{polished}}
$$

The parameter `f` is the fraction of the external surface treated as black anodized aluminium.

The heater is controlled by a temperature-dependent switch.

### Electrical model

The solar generation profile is switched according to the orbit mask, so power is generated during the sunlight part of the orbit and is zero during eclipse.

The peak generated power is estimated with:

$$
P_{\text{gen}} = N_{\text{panels}} \, \eta \, k_{\text{packing}} \, G_s \, A_{\text{face}}
$$

Using the current parameters (3 panels, 30% efficiency, 75% packing factor, 1361 W/m² irradiance and 0.01 m² per panel), this gives approximately 9.19 W during sunlight.

The battery is represented by an ideal energy balance. The net electrical power is integrated and divided by the battery capacity to obtain SoC:

$$
\frac{\text d\text{SoC}}{\text dt} = \frac{P_{\text{gen}} - P_{\text{int}} - P_{\text{heater}}}{E_{\text{max}}}
$$

This is a simplified battery model: it does not include cell electrochemistry, voltage behaviour or internal electrical losses.

## Simulink model

The main model is divided into a thermal network and a power/SoC section. The thermal network includes the battery, chassis, conductive coupling, solar input, Earth IR exchange, deep-space radiation and heater controller.

![Simulink/Simscape model](figures/simulink_architecture.png)

## Main parameters

| Parameter | Value | Unit / note |
|---|---:|---|
| Orbital period | 5400 | s (90 min) |
| Sunlight duration | 3300 | s per orbit |
| Eclipse duration | 2100 | s per orbit |
| Sunlight fraction | 61.1 | % |
| Solar irradiance | 1361 | W/m² |
| Earth effective temperature | 255 | K |
| Deep-space temperature | 3 | K |
| Initial satellite temperature | 293 | K |
| Earth-facing surface fraction (`F`) | 0.30 | - |
| Total external area | 0.06 | m² |
| Battery capacity (`E_max`) | 72000 | J (20 Wh) |
| Chassis mass | 1.0 | kg |
| Battery mass | 0.5 | kg |
| Chassis specific heat | 900 | J/(kg K) |
| Battery specific heat | 1000 | J/(kg K), estimated |
| Nominal internal load | 5 | W |
| Safe Mode base load | 1 | W |
| Heater power | 7 | W |
| Battery temperature limits | 273–308 | K |
| Minimum SoC constraint | 70 | % |

The surface optical properties used in the model are:

| Surface finish           | Solar absorptivity (`alpha`) | Emissivity (`epsilon`) |
| ------------------------ | ---------------------------: | ---------------------: |
| Polished aluminium       |                         0.15 |                   0.05 |
| Black anodized aluminium |                         0.88 |                   0.88 |

The conductive link is defined using an area of `0.00833 m²` and a length of `0.01 m`. The optimization script varies its equivalent thermal resistance (`R_cond`) from 1 to 10 K/W.

## Parameter sweep and objective

`run_optimization.m` performs a grid search over `simSize`^2 configurations. Let $n$ = `simSize`:

- `f`: $n$ values between 0.2 and 1.0;
- `R_cond`: $n$ values between 1 and 10 K/W.

For each configuration, the script runs the Simulink model and evaluates the following constraints after the first three orbits (16,200 s):

- maximum battery temperature no higher than 308 K;
- minimum battery temperature no lower than 273 K;
- minimum SoC no lower than 70%.

The average heater power is calculated during Safe Mode, which is forced to start after five orbits (`t_safe = 27,000 s`). The selected configuration is the valid grid point with the lowest average heater power. It is therefore the best point in the grid that was tested, not necessarily a global optimum outside the selected parameter ranges.

The script prints the selected `f`, `R_cond` and average heater power. It also exports `tradeoff_heatmap.png` and `optimal_timeseries.png` in the current MATLAB working directory.

The following plots show the results for `simSize = 15` (15 values each for `f` and `R_cond`, resulting in 225 simulations). The selected configuration is `f_opt = 0.37`, `R_opt = 1.0 K/W`, with an average heater power of `P_avg = 0.559 W`.
![Time Domain Plots](figures/optimal_timeseries.png)
![Trade-off Heatmap](figures/tradeoff_heatmap.png)
## Running the project

### Requirements

- MATLAB (the project was set up with R2025b)
- Simulink
- Simscape

### Folder structure

```text
.
├── model/
│   └── cubeSatReviewed.slx
├── scripts/
│   ├── setup_parameters.m
│   └── run_optimization.m
├── figures/
└── README.md
```

Open MATLAB in the repository root, add the model and scripts folders to the path, and run the optimization script:

```matlab
addpath('scripts', 'model');
run('scripts/run_optimization.m');
```

The script runs the parameter sweep and then launches one final simulation using the selected configuration.

## Assumptions and limitations

- The thermal model uses two lumped thermal masses and does not resolve temperature gradients inside the chassis, battery pack or individual cells.
- Earth infrared radiation is included, while Earth albedo is neglected.
- The orbital environment is represented with a simplified orbit mask and fixed sunlight/eclipse durations; detailed orbital motion and attitude changes are not modelled.
- Solar-cell efficiency is kept constant.
- The battery is represented by an ideal energy integrator, without electrochemical behaviour or internal electrical losses.
- Deployable solar panels are not modelled as separate thermal masses; their thermal mass and hinge conduction are neglected.

This project is intended as a simplified engineering simulation and a way to explore the thermal/electrical trade-off, rather than as a flight-ready CubeSat thermal model.
