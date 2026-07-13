---
title: Coordinate systems
route: /docs/coordinate-systems
kind: doc
summary: Orthonormal bases, rigid transforms, handedness, and coordinate-space naming for graphics and vision.
updated: 2026-07-12
order: 10
---

A coordinate system gives vector components meaning. In graphics and computer vision, the hard part is rarely one matrix multiplication. It is keeping track of which space a value belongs to and which conventions an API uses.

This note uses column-vector algebra: $$\mathbf{v}'=\mathbf{M}\mathbf{v}$$. The [matrix reference](/docs/3d-matrix-math) explains how that choice differs from memory layout and row-vector algebra.

## Basis and origin

A 3D Cartesian coordinate system can be described by an origin $$\mathbf{o}$$ and three basis vectors $$\mathbf{x}$$, $$\mathbf{y}$$, and $$\mathbf{z}$$. A point with local coordinates $$(a,b,c)$$ corresponds to:

$$
\mathbf{p}=\mathbf{o}+a\mathbf{x}+b\mathbf{y}+c\mathbf{z}.
$$

The basis vectors need not be unit length or perpendicular, but many camera and rigid-body transforms use an orthonormal basis.

## Orthonormal bases

A basis is orthonormal when every basis vector has unit length and every pair is perpendicular:

$$
\lVert\mathbf{x}\rVert=
\lVert\mathbf{y}\rVert=
\lVert\mathbf{z}\rVert=1,
$$

$$
\mathbf{x}\cdot\mathbf{y}=
\mathbf{x}\cdot\mathbf{z}=
\mathbf{y}\cdot\mathbf{z}=0.
$$

The $$3 \times 3$$ matrix $$\mathbf{R}$$ formed from those basis vectors satisfies:

$$
\mathbf{R}^{T}\mathbf{R}=\mathbf{I}.
$$

If $$\det(\mathbf{R})=+1$$, the matrix is a proper rotation. If the determinant is -1, the orthonormal transform also includes a reflection.

## Rigid transforms

A rigid transform combines a proper rotation with translation. In the column-vector convention:

$$
\mathbf{M}=
\begin{bmatrix}
\mathbf{R} & \mathbf{t} \\
\mathbf{0}^{T} & 1
\end{bmatrix}.
$$

It preserves distances and angles. That makes it appropriate for camera poses and solid objects that move without scale or shear.

Its inverse has a useful closed form:

$$
\mathbf{M}^{-1}=
\begin{bmatrix}
\mathbf{R}^{T} & -\mathbf{R}^{T}\mathbf{t} \\
\mathbf{0}^{T} & 1
\end{bmatrix}.
$$

![Rigid transform inverse by transposing rotation and rotating the negative translation](eq53.gif)

*Image credit: [Miyazaki](http://www.cg.info.hiroshima-cu.ac.jp/~miyazaki/knowledge/teche53.html).*

## Handedness

Handedness describes basis orientation, not matrix storage. For a right-handed orthonormal basis:

$$
\hat{\mathbf{x}}\times\hat{\mathbf{y}}=\hat{\mathbf{z}}.
$$

For the corresponding left-handed labeling:

$$
\hat{\mathbf{x}}\times\hat{\mathbf{y}}=-\hat{\mathbf{z}}.
$$

Switching handedness reflects an axis. It is therefore important to identify which space changes handedness. A world space, camera space, projection convention, and screen coordinate system do not have to make the same choice.

## Name transforms by their spaces

Names such as `model`, `view`, and `projection` become ambiguous when a pipeline grows. Encode both source and destination space instead.

For column vectors, `destinationFromSource` reads naturally:

```cpp
mat4 projectionFromModel =
    projectionFromView * viewFromWorld * worldFromModel;
```

The adjacent names show whether composition is valid:

```text
model -> world -> view -> projection
```

The same rule helps with poses. If `worldFromCamera` describes the camera pose in world space, then `cameraFromWorld = inverse(worldFromCamera)` is the view transform.

For row-vector algebra, the equivalent naming style is often `sourceToDestination` because composition reads left to right:

```cpp
mat4 modelToProjection =
    modelToWorld * worldToView * viewToProjection;
```

## Validate a rigid basis

Use floating-point tolerances, then check:

- squared length of each basis vector is near 1;
- pairwise dot products are near 0;
- determinant is near +1 when a reflection is not allowed; and
- the affine row or column matches the chosen vector convention.

```cpp
bool isProperRotation(mat3 rotation, float epsilon) {
  return near(length2(rotation[0]), 1.0f, epsilon) &&
         near(length2(rotation[1]), 1.0f, epsilon) &&
         near(length2(rotation[2]), 1.0f, epsilon) &&
         near(dot(rotation[0], rotation[1]), 0.0f, epsilon) &&
         near(dot(rotation[0], rotation[2]), 0.0f, epsilon) &&
         near(dot(rotation[1], rotation[2]), 0.0f, epsilon) &&
         near(determinant(rotation), 1.0f, epsilon);
}
```

That pseudocode assumes a matrix type whose index operator returns columns. Adapt indexing to the actual API.

## Common mistakes

- Calling an algebra convention "row-major" or "column-major" without saying whether the term means vector orientation, indexing, or memory layout.
- Treating handedness as a consequence of storage layout.
- Reversing a pose by negating translation without first rotating it into the inverse frame.
- Composing transforms with names that do not reveal their source and destination spaces.
- Testing unit length with the sum of absolute components instead of the Euclidean norm.
- Using exact equality for computed floating-point bases.

## Sources

- [Matrix math for 3D graphics](/docs/3d-matrix-math)
- [Naming Convention for Matrix Math](https://www.sebastiansylvan.com/post/matrix_naming_convention/)
- [Inverse matrix of a rotation and translation transform](http://www.cg.info.hiroshima-cu.ac.jp/~miyazaki/knowledge/teche53.html)
- [Stanford CS 248 rigid-transform inverse](http://www.graphics.stanford.edu/courses/cs248-98-fall/Final/q4.html)
